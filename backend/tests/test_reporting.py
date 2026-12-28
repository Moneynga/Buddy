import unittest
from decimal import Decimal

from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app import reporting
from app.models import Audit, Base, Boost, BoostEvent, Flag, Listing, ReportResolution, Review, User


class ReportingTests(unittest.TestCase):
    def setUp(self):
        self.engine = create_engine("sqlite://")
        Base.metadata.create_all(self.engine)
        self.session = Session(self.engine)

    def tearDown(self):
        self.session.close()
        self.engine.dispose()

    def test_empty_overview(self):
        data = reporting.overview(self.session)
        self.assertEqual(data["signups"], 0)
        self.assertEqual(data["listings_by_area"], [])
        self.assertEqual(Decimal(data["boost_income_net"]), 0)
        self.assertEqual(sum(data["ratings"].values()), 0)

    def test_reports_use_persisted_business_data(self):
        s = self.session
        seller = User(username="seller", password="fixture", location="Matero")
        buyer = User(username="buyer", password="fixture", location="Lusaka")
        admin = User(username="admin", password="fixture", location="Lusaka")
        s.add_all([seller, buyer, admin])
        s.flush()
        live = Listing(seller_id=seller.id, name="Chair", price=10, category="Furniture", status="available")
        sold = Listing(seller_id=seller.id, name="Desk", price=20, category="Furniture", status="sold")
        s.add_all([live, sold])
        s.flush()
        boost = Boost(listing_id=live.id, amount=Decimal("15.50"), reference="payment", status="active")
        flag = Flag(user_id=buyer.id, kind="listing", target=live.id, reason="Incorrect description")
        s.add_all([boost, flag, Review(user_id=buyer.id, seller_id=seller.id, listing_id=sold.id, stars=5)])
        s.flush()
        s.add_all([ReportResolution(report_id=flag.id, admin_id=admin.id, category="fraud"),
                   Audit(admin_id=admin.id, action="resolved report"),
                   BoostEvent(boost_id=boost.id, admin_id=admin.id, action="approve", amount=boost.amount, reference="payment")])
        s.commit()
        data = reporting.overview(s)
        self.assertEqual(data["signups"], 3)
        self.assertEqual(data["active_sellers"], 1)
        self.assertEqual(data["listings_by_area"], [{"area": "Matero", "count": 2}])
        self.assertEqual(data["ratings"]["5"], 1)
        self.assertEqual(Decimal(data["boost_income_net"]), Decimal("15.50"))
        self.assertEqual(data["unresolved_reports"], 0)
        self.assertEqual(data["classified_fraud_reports"], 1)
        self.assertEqual(reporting.report_rows(s)[0]["status"], "resolved")
        self.assertEqual(reporting.audit_rows(s)[0]["admin"], "admin")
        self.assertEqual(reporting.boost_events(s, boost.id)[0]["action"], "approve")


if __name__ == "__main__":
    unittest.main()
