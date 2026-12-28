import unittest
from types import SimpleNamespace

from pydantic import ValidationError

from app.location import AreaUpdate, Spot, update_area, update_coordinates


class LocationTests(unittest.TestCase):
    def setUp(self):
        self.user = SimpleNamespace(location="Matero, Lusaka", lat=-15.38, lng=28.25)

    def test_area_is_trimmed_and_validated(self):
        self.assertEqual(AreaUpdate(location="  Kabulonga, Lusaka  ").location, "Kabulonga, Lusaka")
        for area in (" ", "x", "x" * 121):
            with self.subTest(area=area), self.assertRaises(ValidationError):
                AreaUpdate(location=area)

    def test_changed_area_clears_old_coordinates(self):
        update_area(self.user, "Kabulonga, Lusaka")
        self.assertEqual(self.user.location, "Kabulonga, Lusaka")
        self.assertIsNone(self.user.lat)
        self.assertIsNone(self.user.lng)

    def test_case_only_change_preserves_coordinates(self):
        update_area(self.user, "matero, lusaka")
        self.assertEqual((self.user.lat, self.user.lng), (-15.38, 28.25))

    def test_coordinates_are_rounded(self):
        update_coordinates(self.user, Spot(lat=-15.38746, lng=28.25971))
        self.assertEqual((self.user.lat, self.user.lng), (-15.387, 28.26))

    def test_coordinates_require_both_valid_values(self):
        for values in ({"lat": 91, "lng": 0}, {"lat": 0, "lng": 181},
                       {"lat": float("nan"), "lng": 0}, {"lat": 0}):
            with self.subTest(values=values), self.assertRaises(ValidationError):
                Spot(**values)
        self.assertEqual(Spot(lat=-90, lng=180).lng, 180)


if __name__ == "__main__":
    unittest.main()
