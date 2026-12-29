import { useEffect, useMemo, useState } from 'react';
import {
  BadgeCheck,
  CreditCard,
  Download,
  FileText,
  LayoutDashboard,
  LogOut,
  RefreshCw,
  Search,
  ShieldAlert,
  Star,
  Users,
  X,
} from 'lucide-react';
import { API_BASE, adminApi } from './api';

type Staff = { id: number; username: string; email?: string | null; role: string };
type Overview = {
  signups: number;
  active_sellers: number;
  listings_by_area: { area: string; count: number }[];
  sold_listings: number;
  ratings: Record<string, number>;
  boost_income_net: string;
  boost_refunds: string;
  reports: number;
  unresolved_reports: number;
  classified_fraud_reports: number;
};
type AccountRow = { id: number; username: string; phone?: string | null; location: string; verified: boolean; suspended: boolean };
type BoostEvent = { action: string; amount: string; reference: string; created_at: string };
type BoostRow = { id: number; listing_id: number; amount: number; reference: string; status: string; ends?: string | null; events: BoostEvent[] };
type QueueData = {
  ids: { id: number; username: string }[];
  listings: { id: number; name: string; price: number; status: string; flags: string[]; reports: string[]; photos: string[] }[];
};
type ReportRow = { id: number; kind: string; target: number; reporter: string; reason: string; status: string; category?: string | null; created_at: string };
type AuditRow = { id: number; admin: string; action: string; category: string; created_at: string };

type Tab = 'overview' | 'accounts' | 'verification' | 'listings' | 'payments' | 'reports';

export function App() {
  const [staff, setStaff] = useState<Staff | null>(null);
  const [checkingAuth, setCheckingAuth] = useState(true);

  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [challengeUser, setChallengeUser] = useState<string | null>(null);
  const [code, setCode] = useState('');
  const [authError, setAuthError] = useState<string | null>(null);
  const [authBusy, setAuthBusy] = useState(false);

  const [tab, setTab] = useState<Tab>('overview');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const [overview, setOverview] = useState<Overview | null>(null);
  const [users, setUsers] = useState<AccountRow[]>([]);
  const [boosts, setBoosts] = useState<BoostRow[]>([]);
  const [queue, setQueue] = useState<QueueData>({ ids: [], listings: [] });
  const [reports, setReports] = useState<ReportRow[]>([]);
  const [audit, setAudit] = useState<AuditRow[]>([]);

  const [userQuery, setUserQuery] = useState('');
  const [userFilter, setUserFilter] = useState<'all' | 'active' | 'suspended'>('all');
  const [boostFilter, setBoostFilter] = useState<'all' | 'pending' | 'active' | 'refunded'>('all');
  const [auditQuery, setAuditQuery] = useState('');
  const [zoomUrl, setZoomUrl] = useState<{ url: string; title: string } | null>(null);
  const [refundTarget, setRefundTarget] = useState<BoostRow | null>(null);
  const [refundRef, setRefundRef] = useState('');

  useEffect(() => {
    adminApi<Staff>('/auth/me')
      .then((me) => setStaff(me))
      .catch(() => setStaff(null))
      .finally(() => setCheckingAuth(false));
  }, []);

  async function loadAll() {
    setLoading(true);
    setError(null);
    try {
      const [ov, us, bs, q, rp, au] = await Promise.all([
        adminApi<Overview>('/overview'),
        adminApi<AccountRow[]>('/users'),
        adminApi<BoostRow[]>('/boosts'),
        adminApi<QueueData>('/queue'),
        adminApi<ReportRow[]>('/reports'),
        adminApi<AuditRow[]>('/audit'),
      ]);
      setOverview(ov);
      setUsers(us);
      setBoosts(bs);
      setQueue(q);
      setReports(rp);
      setAudit(au);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Failed to load admin data');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    if (staff) loadAll();
  }, [staff]);

  async function handleLogin(e: React.FormEvent) {
    e.preventDefault();
    setAuthError(null);
    setAuthBusy(true);
    try {
      const res = await adminApi<{ challenge_required: boolean; username: string }>('/auth/login', {
        method: 'POST',
        body: JSON.stringify({ username, password }),
      });
      setChallengeUser(res.username);
    } catch (err) {
      setAuthError(err instanceof Error ? err.message : 'Login failed');
    } finally {
      setAuthBusy(false);
    }
  }

  async function handleVerify(e: React.FormEvent) {
    e.preventDefault();
    if (!challengeUser) return;
    setAuthError(null);
    setAuthBusy(true);
    try {
      const res = await adminApi<{ staff: Staff }>('/auth/verify', {
        method: 'POST',
        body: JSON.stringify({ username: challengeUser, code }),
      });
      setStaff(res.staff);
      setChallengeUser(null);
      setCode('');
      setPassword('');
    } catch (err) {
      setAuthError(err instanceof Error ? err.message : 'Verification failed');
    } finally {
      setAuthBusy(false);
    }
  }

  async function handleLogout() {
    await adminApi('/auth/logout', { method: 'POST' }).catch(() => {});
    setStaff(null);
  }

  async function runAction(fn: () => Promise<unknown>) {
    try {
      await fn();
      await loadAll();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Action failed');
    }
  }

  function exportCsv(filename: string, rows: string[][]) {
    const csv = rows.map((r) => r.map((c) => `"${String(c).replace(/"/g, '""')}"`).join(',')).join('\n');
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    a.click();
    URL.revokeObjectURL(url);
  }

  const filteredUsers = useMemo(() => {
    const q = userQuery.toLowerCase();
    return users.filter((u) => {
      const matchQ =
        !q ||
        u.username.toLowerCase().includes(q) ||
        (u.phone ?? '').toLowerCase().includes(q) ||
        u.location.toLowerCase().includes(q);
      const matchF =
        userFilter === 'all' ||
        (userFilter === 'active' && !u.suspended) ||
        (userFilter === 'suspended' && u.suspended);
      return matchQ && matchF;
    });
  }, [users, userQuery, userFilter]);

  const filteredBoosts = useMemo(
    () => boosts.filter((b) => boostFilter === 'all' || b.status === boostFilter),
    [boosts, boostFilter]
  );

  const filteredAudit = useMemo(() => {
    const q = auditQuery.toLowerCase();
    return audit.filter((a) => !q || a.action.toLowerCase().includes(q) || a.admin.toLowerCase().includes(q));
  }, [audit, auditQuery]);

  if (checkingAuth) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[#141416] text-white/70">
        Checking staff session...
      </div>
    );
  }

  if (!staff) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[#141416] p-6">
        <div className="w-full max-w-md bg-[#1E1E22] border border-white/10 rounded-3xl p-8 shadow-2xl">
          <div className="flex items-center gap-3 mb-6">
            <div className="w-11 h-11 rounded-2xl bg-[#FFD60A] text-[#141416] font-extrabold text-xl grid place-items-center">
              B
            </div>
            <div>
              <h1 className="text-2xl font-extrabold">Buddy Admin Console</h1>
              <p className="text-xs text-white/60">Staff accounts only • Isolated session</p>
            </div>
          </div>

          {authError && (
            <div className="mb-4 rounded-xl bg-red-500/15 border border-red-500/30 px-4 py-3 text-sm text-red-300">
              {authError}
            </div>
          )}

          {!challengeUser ? (
            <form onSubmit={handleLogin} className="space-y-4">
              <div>
                <label className="block text-xs text-white/60 mb-1">Staff Username</label>
                <input
                  className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
                  value={username}
                  onChange={(e) => setUsername(e.target.value)}
                  placeholder="staff_username"
                  required
                />
              </div>
              <div>
                <label className="block text-xs text-white/60 mb-1">Password</label>
                <input
                  type="password"
                  className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="••••••••"
                  required
                />
              </div>
              <button
                disabled={authBusy}
                className="w-full rounded-full bg-[#FFD60A] text-[#141416] font-bold py-3 hover:brightness-95 disabled:opacity-50"
              >
                {authBusy ? 'Signing in...' : 'Continue'}
              </button>
            </form>
          ) : (
            <form onSubmit={handleVerify} className="space-y-4">
              <p className="text-sm text-white/75">
                Enter the 6-digit two-step verification code for <span className="text-[#FFD60A] font-bold">@{challengeUser}</span>.
              </p>
              <input
                className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-center tracking-[0.4em] text-lg font-bold outline-none focus:ring-2 focus:ring-[#FFD60A]"
                value={code}
                onChange={(e) => setCode(e.target.value)}
                maxLength={6}
                placeholder="000000"
                required
              />
              <button
                disabled={authBusy}
                className="w-full rounded-full bg-[#FFD60A] text-[#141416] font-bold py-3 hover:brightness-95 disabled:opacity-50"
              >
                {authBusy ? 'Verifying...' : 'Verify & Open Console'}
              </button>
              <button
                type="button"
                onClick={() => {
                  setChallengeUser(null);
                  setCode('');
                }}
                className="w-full text-xs text-white/60 hover:text-white"
              >
                Use another staff account
              </button>
            </form>
          )}
        </div>
      </div>
    );
  }

  const navItems: { id: Tab; label: string; icon: React.ReactNode; badge?: number }[] = [
    { id: 'overview', label: 'Overview', icon: <LayoutDashboard size={18} /> },
    { id: 'accounts', label: 'Accounts', icon: <Users size={18} />, badge: users.length },
    { id: 'verification', label: 'Verification', icon: <BadgeCheck size={18} />, badge: queue.ids.length },
    { id: 'listings', label: 'Listing Review', icon: <ShieldAlert size={18} />, badge: queue.listings.length },
    { id: 'payments', label: 'Payments', icon: <CreditCard size={18} />, badge: boosts.filter((b) => b.status === 'pending').length },
    { id: 'reports', label: 'Reports & Audit', icon: <FileText size={18} />, badge: overview?.unresolved_reports },
  ];

  return (
    <div className="min-h-screen flex bg-[#141416] text-white">
      <aside className="w-64 shrink-0 bg-[#1B1B1F] border-r border-white/10 flex flex-col p-4">
        <div className="flex items-center gap-3 px-2 py-3 mb-4">
          <div className="w-9 h-9 rounded-xl bg-[#FFD60A] text-[#141416] font-extrabold grid place-items-center">B</div>
          <div>
            <div className="font-extrabold text-base leading-tight">Buddy Admin</div>
            <div className="text-xs text-white/50">@{staff.username} • {staff.role}</div>
          </div>
        </div>

        <nav className="flex-1 space-y-1">
          {navItems.map((n) => (
            <button
              key={n.id}
              onClick={() => setTab(n.id)}
              className={`w-full flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-semibold transition ${
                tab === n.id ? 'bg-[#FFD60A] text-[#141416]' : 'text-white/75 hover:bg-white/5'
              }`}
            >
              {n.icon}
              <span className="flex-1 text-left">{n.label}</span>
              {n.badge !== undefined && n.badge > 0 && (
                <span
                  className={`text-xs px-2 py-0.5 rounded-full font-bold ${
                    tab === n.id ? 'bg-[#141416] text-[#FFD60A]' : 'bg-white/10 text-white'
                  }`}
                >
                  {n.badge}
                </span>
              )}
            </button>
          ))}
        </nav>

        <button
          onClick={handleLogout}
          className="flex items-center gap-2 px-3 py-2.5 rounded-xl text-sm text-white/70 hover:bg-white/5"
        >
          <LogOut size={16} /> Log out
        </button>
      </aside>

      <main className="flex-1 min-w-0 p-8 overflow-y-auto">
        <header className="flex items-center justify-between mb-6">
          <h2 className="text-2xl font-extrabold capitalize">{navItems.find((n) => n.id === tab)?.label}</h2>
          <button
            onClick={loadAll}
            disabled={loading}
            className="inline-flex items-center gap-2 rounded-full bg-[#232327] px-4 py-2 text-sm font-semibold hover:bg-white/10"
          >
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Refresh
          </button>
        </header>

        {error && (
          <div className="mb-6 rounded-2xl bg-red-500/15 border border-red-500/30 px-4 py-3 text-sm text-red-300 flex items-center justify-between">
            <span>{error}</span>
            <button onClick={() => setError(null)}><X size={16} /></button>
          </div>
        )}

        {tab === 'overview' && overview && (
          <div className="space-y-6">
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
              <KpiCard label="Total Signups" value={overview.signups} />
              <KpiCard label="Active Sellers" value={overview.active_sellers} />
              <KpiCard label="Sold Listings" value={overview.sold_listings} />
              <KpiCard label="Boost Income (Active)" value={`K${overview.boost_income_net}`} accent />
              <KpiCard label="Boost Refunds" value={`K${overview.boost_refunds}`} />
              <KpiCard label="Pending ID Checks" value={queue.ids.length} />
              <KpiCard label="Unresolved Reports" value={overview.unresolved_reports} />
              <KpiCard label="Fraud Reports" value={overview.classified_fraud_reports} />
            </div>

            <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
              <section className="bg-[#1E1E22] border border-white/10 rounded-2xl p-5">
                <h3 className="font-bold text-lg mb-4">Listings by Area</h3>
                {overview.listings_by_area.length === 0 ? (
                  <p className="text-sm text-white/50">No published listings yet.</p>
                ) : (
                  <div className="space-y-3">
                    {overview.listings_by_area.map((row) => (
                      <div key={row.area} className="flex items-center justify-between text-sm">
                        <span className="text-white/80">{row.area}</span>
                        <span className="font-bold text-[#FFD60A]">{row.count}</span>
                      </div>
                    ))}
                  </div>
                )}
              </section>

              <section className="bg-[#1E1E22] border border-white/10 rounded-2xl p-5">
                <h3 className="font-bold text-lg mb-4">Seller Ratings Distribution</h3>
                <div className="space-y-3">
                  {[5, 4, 3, 2, 1].map((star) => {
                    const count = overview.ratings[String(star)] ?? 0;
                    const total = Object.values(overview.ratings).reduce((a, b) => a + b, 0) || 1;
                    const pct = Math.round((count / total) * 100);
                    return (
                      <div key={star} className="flex items-center gap-3 text-sm">
                        <span className="w-14 inline-flex items-center gap-1 font-semibold">
                          {star} <Star size={14} className="text-[#FFD60A] fill-[#FFD60A]" />
                        </span>
                        <div className="flex-1 h-2.5 bg-[#2A2A30] rounded-full overflow-hidden">
                          <div className="h-full bg-[#FFD60A]" style={{ width: `${pct}%` }} />
                        </div>
                        <span className="w-10 text-right text-white/70">{count}</span>
                      </div>
                    );
                  })}
                </div>
              </section>
            </div>
          </div>
        )}

        {tab === 'accounts' && (
          <div className="space-y-4">
            <div className="flex flex-wrap gap-3">
              <div className="relative flex-1 min-w-[240px]">
                <Search size={16} className="absolute left-3.5 top-3.5 text-white/40" />
                <input
                  className="w-full rounded-2xl bg-[#1E1E22] border border-white/10 pl-10 pr-4 py-2.5 text-sm outline-none focus:border-[#FFD60A]"
                  placeholder="Search username, phone, or area..."
                  value={userQuery}
                  onChange={(e) => setUserQuery(e.target.value)}
                />
              </div>
              {(['all', 'active', 'suspended'] as const).map((f) => (
                <button
                  key={f}
                  onClick={() => setUserFilter(f)}
                  className={`px-4 py-2 rounded-full text-sm font-semibold capitalize ${
                    userFilter === f ? 'bg-[#FFD60A] text-[#141416]' : 'bg-[#1E1E22] text-white/70'
                  }`}
                >
                  {f}
                </button>
              ))}
            </div>

            <div className="bg-[#1E1E22] border border-white/10 rounded-2xl overflow-hidden">
              <table className="w-full text-sm text-left">
                <thead className="bg-white/5 text-white/60 text-xs uppercase">
                  <tr>
                    <th className="px-4 py-3">Username</th>
                    <th className="px-4 py-3">Phone</th>
                    <th className="px-4 py-3">Area</th>
                    <th className="px-4 py-3">Verified</th>
                    <th className="px-4 py-3">Status</th>
                    <th className="px-4 py-3 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-white/10">
                  {filteredUsers.map((u) => (
                    <tr key={u.id}>
                      <td className="px-4 py-3 font-bold">@{u.username}</td>
                      <td className="px-4 py-3 text-white/75">{u.phone ?? '—'}</td>
                      <td className="px-4 py-3 text-white/75">{u.location}</td>
                      <td className="px-4 py-3">{u.verified ? 'Verified' : 'Unverified'}</td>
                      <td className="px-4 py-3">
                        <span
                          className={`px-2.5 py-0.5 rounded-full text-xs font-bold ${
                            u.suspended ? 'bg-red-500/20 text-red-300' : 'bg-emerald-500/20 text-emerald-300'
                          }`}
                        >
                          {u.suspended ? 'Suspended' : 'Active'}
                        </span>
                      </td>
                      <td className="px-4 py-3 text-right">
                        <button
                          onClick={() => runAction(() => adminApi(`/users/${u.id}/suspend`, { method: 'POST' }))}
                          className="text-xs font-bold px-3 py-1.5 rounded-full bg-white/10 hover:bg-white/20"
                        >
                          {u.suspended ? 'Unsuspend' : 'Suspend'}
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {tab === 'verification' && (
          <div className="space-y-4">
            {queue.ids.length === 0 ? (
              <EmptyBox title="No pending ID checks" subtitle="All seller selfie and NRC submissions have been reviewed." />
            ) : (
              queue.ids.map((v) => (
                <div key={v.id} className="bg-[#1E1E22] border border-white/10 rounded-2xl p-5 space-y-4">
                  <div className="flex items-center justify-between">
                    <div>
                      <div className="font-bold text-lg">@{v.username}</div>
                      <div className="text-xs text-white/50">Verification #{v.id} • Viewing is audit-logged</div>
                    </div>
                    <div className="flex gap-2">
                      <button
                        onClick={() => runAction(() => adminApi(`/verification/${v.id}/approve`, { method: 'POST' }))}
                        className="px-4 py-2 rounded-full bg-emerald-500 text-white text-sm font-bold"
                      >
                        Approve
                      </button>
                      <button
                        onClick={() => runAction(() => adminApi(`/verification/${v.id}/reject`, { method: 'POST' }))}
                        className="px-4 py-2 rounded-full bg-red-500/20 text-red-300 text-sm font-bold"
                      >
                        Reject
                      </button>
                    </div>
                  </div>
                  <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                    {(['selfie', 'nrc'] as const).map((which) => {
                      const src = `${API_BASE}/api/v1/admin/verification/${v.id}/${which}`;
                      return (
                        <button
                          key={which}
                          onClick={() => setZoomUrl({ url: src, title: `@${v.username} — ${which.toUpperCase()}` })}
                          className="group relative rounded-xl overflow-hidden bg-[#141416] border border-white/10 text-left"
                        >
                          <img src={src} alt={which} className="w-full h-56 object-cover" />
                          <div className="px-3 py-2 text-xs font-bold uppercase text-white/70">
                            {which} (click to zoom)
                          </div>
                        </button>
                      );
                    })}
                  </div>
                </div>
              ))
            )}
          </div>
        )}

        {tab === 'listings' && (
          <div className="space-y-4">
            {queue.listings.length === 0 ? (
              <EmptyBox title="Listing review queue is clear" subtitle="No pending or flagged listings awaiting review." />
            ) : (
              queue.listings.map((l) => (
                <div key={l.id} className="bg-[#1E1E22] border border-white/10 rounded-2xl p-5 space-y-3">
                  <div className="flex items-start justify-between gap-4">
                    <div>
                      <div className="font-bold text-lg">{l.name} • K{l.price}</div>
                      <div className="text-xs text-amber-300 mt-1">
                        {[l.status, ...l.flags, ...l.reports].join(' • ')}
                      </div>
                    </div>
                    <div className="flex gap-2">
                      <button
                        onClick={() => runAction(() => adminApi(`/listings/${l.id}/approve`, { method: 'POST' }))}
                        className="px-4 py-2 rounded-full bg-emerald-500 text-white text-sm font-bold"
                      >
                        Approve
                      </button>
                      <button
                        onClick={() => runAction(() => adminApi(`/listings/${l.id}/reject`, { method: 'POST' }))}
                        className="px-4 py-2 rounded-full bg-red-500/20 text-red-300 text-sm font-bold"
                      >
                        Reject
                      </button>
                    </div>
                  </div>
                  <div className="flex gap-3 overflow-x-auto pb-1">
                    {l.photos.map((p) => (
                      <img
                        key={p}
                        src={`${API_BASE}${p}`}
                        alt={l.name}
                        onClick={() => setZoomUrl({ url: `${API_BASE}${p}`, title: l.name })}
                        className="w-36 h-36 rounded-xl object-cover cursor-pointer border border-white/10"
                      />
                    ))}
                  </div>
                </div>
              ))
            )}
          </div>
        )}

        {tab === 'payments' && (
          <div className="space-y-4">
            <div className="flex gap-2">
              {(['all', 'pending', 'active', 'refunded'] as const).map((f) => (
                <button
                  key={f}
                  onClick={() => setBoostFilter(f)}
                  className={`px-4 py-2 rounded-full text-sm font-semibold uppercase ${
                    boostFilter === f ? 'bg-[#FFD60A] text-[#141416]' : 'bg-[#1E1E22] text-white/70'
                  }`}
                >
                  {f}
                </button>
              ))}
            </div>
            {filteredBoosts.length === 0 ? (
              <EmptyBox title="No boost payments" subtitle="No payments match the selected filter." />
            ) : (
              <div className="space-y-3">
                {filteredBoosts.map((b) => (
                  <div key={b.id} className="bg-[#1E1E22] border border-white/10 rounded-2xl p-5 flex flex-wrap items-center justify-between gap-4">
                    <div>
                      <div className="font-bold">K{b.amount} • Ref: {b.reference}</div>
                      <div className="text-xs text-white/60">
                        Boost #{b.id} • Listing #{b.listing_id} • Status: <span className="uppercase font-bold text-[#FFD60A]">{b.status}</span>
                      </div>
                    </div>
                    <div className="flex gap-2">
                      {b.status === 'pending' && (
                        <button
                          onClick={() => runAction(() => adminApi(`/boosts/${b.id}/approve`, { method: 'POST' }))}
                          className="px-4 py-2 rounded-full bg-[#FFD60A] text-[#141416] text-sm font-bold"
                        >
                          Approve
                        </button>
                      )}
                      {b.status !== 'refunded' && (
                        <button
                          onClick={() => {
                            setRefundTarget(b);
                            setRefundRef('');
                          }}
                          className="px-4 py-2 rounded-full bg-white/10 text-sm font-bold"
                        >
                          Record refund
                        </button>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        {tab === 'reports' && (
          <div className="space-y-8">
            <section className="space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="font-bold text-lg">Reports</h3>
                <button
                  onClick={() =>
                    exportCsv('buddy-reports.csv', [
                      ['ID', 'Kind', 'Target', 'Reporter', 'Reason', 'Status', 'Category', 'Created'],
                      ...reports.map((r) => [String(r.id), r.kind, String(r.target), r.reporter, r.reason, r.status, r.category ?? '', r.created_at]),
                    ])
                  }
                  className="inline-flex items-center gap-2 px-4 py-2 rounded-full bg-[#1E1E22] text-sm font-semibold"
                >
                  <Download size={15} /> Export CSV
                </button>
              </div>
              {reports.length === 0 ? (
                <EmptyBox title="No reports" subtitle="User and listing reports will appear here." />
              ) : (
                reports.map((r) => (
                  <div key={r.id} className="bg-[#1E1E22] border border-white/10 rounded-2xl p-4 flex flex-wrap items-center justify-between gap-4">
                    <div>
                      <div className="font-bold">{r.kind.toUpperCase()} #{r.target} • {r.reason}</div>
                      <div className="text-xs text-white/60">Reported by @{r.reporter} • {r.created_at}</div>
                    </div>
                    {r.status === 'open' ? (
                      <div className="flex gap-2">
                        <button
                          onClick={() => runAction(() => adminApi(`/reports/${r.id}/resolve?category=fraud`, { method: 'POST' }))}
                          className="px-3 py-1.5 rounded-full bg-red-500/20 text-red-300 text-xs font-bold"
                        >
                          Resolve: Fraud
                        </button>
                        <button
                          onClick={() => runAction(() => adminApi(`/reports/${r.id}/resolve?category=other`, { method: 'POST' }))}
                          className="px-3 py-1.5 rounded-full bg-white/10 text-xs font-bold"
                        >
                          Resolve: Other
                        </button>
                      </div>
                    ) : (
                      <span className="px-3 py-1 rounded-full bg-emerald-500/20 text-emerald-300 text-xs font-bold">
                        Resolved ({r.category})
                      </span>
                    )}
                  </div>
                ))
              )}
            </section>

            <section className="space-y-3">
              <div className="flex items-center justify-between gap-4">
                <h3 className="font-bold text-lg">Audit Log</h3>
                <button
                  onClick={() =>
                    exportCsv('buddy-audit.csv', [
                      ['ID', 'Staff', 'Action', 'Created'],
                      ...filteredAudit.map((a) => [String(a.id), a.admin, a.action, a.created_at]),
                    ])
                  }
                  className="inline-flex items-center gap-2 px-4 py-2 rounded-full bg-[#1E1E22] text-sm font-semibold"
                >
                  <Download size={15} /> Export CSV
                </button>
              </div>
              <input
                className="w-full rounded-2xl bg-[#1E1E22] border border-white/10 px-4 py-2.5 text-sm outline-none focus:border-[#FFD60A]"
                placeholder="Filter audit actions or staff username..."
                value={auditQuery}
                onChange={(e) => setAuditQuery(e.target.value)}
              />
              <div className="bg-[#1E1E22] border border-white/10 rounded-2xl divide-y divide-white/10">
                {filteredAudit.map((a) => (
                  <div key={a.id} className="px-4 py-3 flex items-center justify-between text-sm">
                    <div>
                      <span className="font-bold text-[#FFD60A]">@{a.admin}</span>{' '}
                      <span className="text-white/85">{a.action}</span>
                    </div>
                    <span className="text-xs text-white/50">{a.created_at}</span>
                  </div>
                ))}
              </div>
            </section>
          </div>
        )}
      </main>

      {zoomUrl && (
        <div className="fixed inset-0 bg-black/80 z-50 flex items-center justify-center p-6" onClick={() => setZoomUrl(null)}>
          <div className="max-w-3xl w-full bg-[#1E1E22] rounded-2xl p-4 space-y-3" onClick={(e) => e.stopPropagation()}>
            <div className="flex items-center justify-between">
              <div className="font-bold">{zoomUrl.title}</div>
              <button onClick={() => setZoomUrl(null)}><X size={18} /></button>
            </div>
            <img src={zoomUrl.url} alt={zoomUrl.title} className="w-full max-h-[75vh] object-contain rounded-xl bg-black" />
          </div>
        </div>
      )}

      {refundTarget && (
        <div className="fixed inset-0 bg-black/80 z-50 flex items-center justify-center p-6">
          <div className="max-w-md w-full bg-[#1E1E22] border border-white/10 rounded-2xl p-6 space-y-4">
            <h3 className="font-bold text-lg">Record refund for Boost #{refundTarget.id}</h3>
            <p className="text-xs text-white/60">Send the refund via MoMo or Airtel Money first, then record its transaction ID here.</p>
            <input
              className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
              placeholder="Refund transaction ID"
              value={refundRef}
              onChange={(e) => setRefundRef(e.target.value)}
            />
            <div className="flex justify-end gap-2">
              <button onClick={() => setRefundTarget(null)} className="px-4 py-2 rounded-full bg-white/10 text-sm">Cancel</button>
              <button
                onClick={async () => {
                  const target = refundTarget;
                  setRefundTarget(null);
                  await runAction(() =>
                    adminApi(`/boosts/${target.id}/refund?note=${encodeURIComponent(refundRef.trim())}`, { method: 'POST' })
                  );
                }}
                disabled={!refundRef.trim()}
                className="px-4 py-2 rounded-full bg-[#FFD60A] text-[#141416] text-sm font-bold disabled:opacity-50"
              >
                Save refund
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

function KpiCard({ label, value, accent = false }: { label: string; value: string | number; accent?: boolean }) {
  return (
    <div className="bg-[#1E1E22] border border-white/10 rounded-2xl p-5">
      <div className="text-xs text-white/60">{label}</div>
      <div className={`text-3xl font-extrabold mt-2 ${accent ? 'text-[#FFD60A]' : 'text-white'}`}>{value}</div>
    </div>
  );
}

function EmptyBox({ title, subtitle }: { title: string; subtitle: string }) {
  return (
    <div className="bg-[#1E1E22] border border-white/10 rounded-2xl p-10 text-center">
      <div className="font-bold text-lg">{title}</div>
      <div className="text-sm text-white/60 mt-1">{subtitle}</div>
    </div>
  );
}

export default App;
