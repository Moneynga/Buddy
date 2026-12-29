import { useEffect, useState } from 'react';
import {
  BadgeCheck,
  Bolt,
  CheckCircle2,
  LogOut,
  MessageSquare,
  Package,
  Plus,
  RefreshCw,
  Send,
  Store,
  Trash2,
  Upload,
  X,
} from 'lucide-react';
import { API_BASE, sellerApi } from './api';

type SellerProfile = {
  id: number;
  username: string;
  location: string;
  picture?: string | null;
  verified: boolean;
  phone?: string | null;
};

type SellerListing = {
  id: number;
  name: string;
  price: number;
  category: string;
  description: string;
  photo?: string | null;
  status: string;
  boost?: { status: string; ends?: string | null } | null;
};

type ShopData = SellerProfile & {
  sales: number;
  rating: number;
  followers: number;
  listings: SellerListing[];
};

type ChatPreview = { id: number; username: string; last: string };
type ChatMsg = { text: string; mine: boolean };

type Tab = 'shop' | 'add' | 'chats' | 'verify';

const CATEGORIES = ['Clothes', 'Shoes', 'Phones', 'Electronics', 'Bags', 'Accessories', 'Other'];

export function App() {
  const [seller, setSeller] = useState<SellerProfile | null>(null);
  const [checking, setChecking] = useState(true);
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [authError, setAuthError] = useState<string | null>(null);
  const [authBusy, setAuthBusy] = useState(false);

  const [tab, setTab] = useState<Tab>('shop');
  const [shop, setShop] = useState<ShopData | null>(null);
  const [chats, setChats] = useState<ChatPreview[]>([]);
  const [activeChat, setActiveChat] = useState<ChatPreview | null>(null);
  const [messages, setMessages] = useState<ChatMsg[]>([]);
  const [replyText, setReplyText] = useState('');

  const [loading, setLoading] = useState(false);
  const [notice, setNotice] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  // New listing form
  const [name, setName] = useState('');
  const [price, setPrice] = useState('');
  const [category, setCategory] = useState('Clothes');
  const [description, setDescription] = useState('');
  const [photos, setPhotos] = useState<File[]>([]);
  const [posting, setPosting] = useState(false);

  // Boost modal
  const [boostListing, setBoostListing] = useState<SellerListing | null>(null);
  const [boostDays, setBoostDays] = useState<3 | 7 | 14>(7);
  const [boostRef, setBoostRef] = useState('');

  // Profile & verification
  const [area, setArea] = useState('');
  const [selfieFile, setSelfieFile] = useState<File | null>(null);
  const [nrcFile, setNrcFile] = useState<File | null>(null);

  useEffect(() => {
    sellerApi<SellerProfile>('/me')
      .then((u) => {
        setSeller(u);
        setArea(u.location);
      })
      .catch(() => setSeller(null))
      .finally(() => setChecking(false));
  }, []);

  async function loadDashboard() {
    setLoading(true);
    setError(null);
    try {
      const [s, c] = await Promise.all([
        sellerApi<ShopData>('/shop'),
        sellerApi<ChatPreview[]>('/chats'),
      ]);
      setShop(s);
      setChats(c);
      setArea(s.location);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Failed to load seller data');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    if (seller) loadDashboard();
  }, [seller]);

  async function openChat(c: ChatPreview) {
    setActiveChat(c);
    try {
      const hist = await sellerApi<ChatMsg[]>(`/chats/${c.id}`);
      setMessages(hist);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not load chat');
    }
  }

  async function handleSendReply(e: React.FormEvent) {
    e.preventDefault();
    if (!activeChat || !replyText.trim()) return;
    const text = replyText.trim();
    setReplyText('');
    setMessages((prev) => [...prev, { text, mine: true }]);
    try {
      await sellerApi(`/chats/${activeChat.id}`, {
        method: 'POST',
        body: JSON.stringify({ text }),
      });
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not send message');
    }
  }

  async function handleLogin(e: React.FormEvent) {
    e.preventDefault();
    setAuthError(null);
    setAuthBusy(true);
    try {
      const res = await sellerApi<{ user: SellerProfile }>('/auth/login', {
        method: 'POST',
        body: JSON.stringify({ username, password }),
      });
      setSeller(res.user);
      setPassword('');
    } catch (err) {
      setAuthError(err instanceof Error ? err.message : 'Login failed');
    } finally {
      setAuthBusy(false);
    }
  }

  async function handleLogout() {
    await sellerApi('/auth/logout', { method: 'POST' }).catch(() => {});
    setSeller(null);
    setShop(null);
  }

  async function handleCreateListing(e: React.FormEvent) {
    e.preventDefault();
    if (photos.length < 3) {
      setError('Add at least 3 product photos.');
      return;
    }
    setPosting(true);
    setError(null);
    try {
      const created = await sellerApi<SellerListing>('/listings', {
        method: 'POST',
        body: JSON.stringify({ name, price: Number(price), category, description }),
      });
      for (const f of photos) {
        const fd = new FormData();
        fd.append('file', f);
        await sellerApi(`/listings/${created.id}/photo`, { method: 'POST', body: fd });
      }
      const sub = await sellerApi<{ status: string }>(`/listings/${created.id}/submit`, { method: 'POST' });
      setNotice(sub.status === 'pending' ? 'Listing submitted for Buddy team approval.' : 'Listing is now live!');
      setName('');
      setPrice('');
      setDescription('');
      setPhotos([]);
      setTab('shop');
      await loadDashboard();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to create listing');
    } finally {
      setPosting(false);
    }
  }

  async function updateStatus(lid: number, status: 'available' | 'sold' | 'deleted') {
    if (status === 'deleted' && !window.confirm('Delete this listing permanently?')) return;
    try {
      await sellerApi(`/listings/${lid}/status/${status}`, { method: 'PATCH' });
      await loadDashboard();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Update failed');
    }
  }

  async function handleBoostSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!boostListing || !boostRef.trim()) return;
    const amounts = { 3: 50, 7: 100, 14: 180 };
    try {
      await sellerApi('/boosts', {
        method: 'POST',
        body: JSON.stringify({
          listing_id: boostListing.id,
          amount: amounts[boostDays],
          reference: boostRef.trim(),
        }),
      });
      setBoostListing(null);
      setBoostRef('');
      setNotice('Boost payment submitted for approval.');
      await loadDashboard();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Boost failed');
    }
  }

  async function handleAreaSave(e: React.FormEvent) {
    e.preventDefault();
    try {
      await sellerApi('/area', { method: 'PATCH', body: JSON.stringify({ location: area }) });
      setNotice('Shop area updated.');
      await loadDashboard();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to update area');
    }
  }

  async function handleVerificationSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!selfieFile || !nrcFile) {
      setError('Select both a selfie and an NRC photo.');
      return;
    }
    try {
      const fd = new FormData();
      fd.append('selfie', selfieFile);
      fd.append('nrc', nrcFile);
      await sellerApi('/verification', { method: 'POST', body: fd });
      setSelfieFile(null);
      setNrcFile(null);
      setNotice('Verification submitted for review.');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Verification failed');
    }
  }

  if (checking) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[#141416] text-white/70">
        Checking seller session...
      </div>
    );
  }

  if (!seller) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[#141416] p-6">
        <div className="w-full max-w-md bg-[#1E1E22] border border-white/10 rounded-3xl p-8 shadow-2xl">
          <div className="flex items-center gap-3 mb-6">
            <div className="w-11 h-11 rounded-2xl bg-[#FFD60A] text-[#141416] font-extrabold text-xl grid place-items-center">
              B
            </div>
            <div>
              <h1 className="text-2xl font-extrabold">Buddy Seller Studio</h1>
              <p className="text-xs text-white/60">Manage your shop, listings & buyer chats</p>
            </div>
          </div>

          {authError && (
            <div className="mb-4 rounded-xl bg-red-500/15 border border-red-500/30 px-4 py-3 text-sm text-red-300">
              {authError}
            </div>
          )}

          <form onSubmit={handleLogin} className="space-y-4">
            <input
              className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
              value={username}
              onChange={(e) => setUsername(e.target.value)}
              placeholder="Marketplace username"
              required
            />
            <input
              type="password"
              className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="Password"
              required
            />
            <button
              disabled={authBusy}
              className="w-full rounded-full bg-[#FFD60A] text-[#141416] font-bold py-3 hover:brightness-95 disabled:opacity-50"
            >
              {authBusy ? 'Signing in...' : 'Log in to Seller Studio'}
            </button>
          </form>
        </div>
      </div>
    );
  }

  const navItems: { id: Tab; label: string; icon: React.ReactNode }[] = [
    { id: 'shop', label: 'My Shop', icon: <Store size={18} /> },
    { id: 'add', label: 'New Listing', icon: <Plus size={18} /> },
    { id: 'chats', label: 'Buyer Chats', icon: <MessageSquare size={18} /> },
    { id: 'verify', label: 'Verification & Area', icon: <BadgeCheck size={18} /> },
  ];

  return (
    <div className="min-h-screen flex bg-[#141416] text-white">
      <aside className="w-64 shrink-0 bg-[#1B1B1F] border-r border-white/10 flex flex-col p-4">
        <div className="flex items-center gap-3 px-2 py-3 mb-4">
          <div className="w-9 h-9 rounded-xl bg-[#FFD60A] text-[#141416] font-extrabold grid place-items-center">B</div>
          <div className="min-w-0">
            <div className="font-extrabold text-base truncate flex items-center gap-1">
              @{seller.username}
              {seller.verified && <BadgeCheck size={15} className="text-sky-400 shrink-0" />}
            </div>
            <div className="text-xs text-white/50 truncate">{seller.location}</div>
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
              <span>{n.label}</span>
            </button>
          ))}
        </nav>

        <button onClick={handleLogout} className="flex items-center gap-2 px-3 py-2.5 rounded-xl text-sm text-white/70 hover:bg-white/5">
          <LogOut size={16} /> Log out
        </button>
      </aside>

      <main className="flex-1 min-w-0 p-8 overflow-y-auto">
        <header className="flex items-center justify-between mb-6">
          <h2 className="text-2xl font-extrabold">{navItems.find((n) => n.id === tab)?.label}</h2>
          <button
            onClick={loadDashboard}
            disabled={loading}
            className="inline-flex items-center gap-2 rounded-full bg-[#232327] px-4 py-2 text-sm font-semibold hover:bg-white/10"
          >
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Refresh
          </button>
        </header>

        {notice && (
          <div className="mb-4 rounded-2xl bg-[#FFD60A]/15 border border-[#FFD60A]/30 px-4 py-3 text-sm text-[#FFD60A] flex items-center justify-between">
            <span>{notice}</span>
            <button onClick={() => setNotice(null)}><X size={16} /></button>
          </div>
        )}
        {error && (
          <div className="mb-4 rounded-2xl bg-red-500/15 border border-red-500/30 px-4 py-3 text-sm text-red-300 flex items-center justify-between">
            <span>{error}</span>
            <button onClick={() => setError(null)}><X size={16} /></button>
          </div>
        )}

        {tab === 'shop' && shop && (
          <div className="space-y-6">
            <div className="grid grid-cols-1 sm:grid-cols-4 gap-4">
              <Stat label="Listings" value={shop.listings.length} />
              <Stat label="Followers" value={shop.followers} />
              <Stat label="Good Sales" value={shop.sales} />
              <Stat label="Rating" value={shop.rating > 0 ? shop.rating.toFixed(1) : '—'} highlight />
            </div>

            {shop.listings.length === 0 ? (
              <div className="bg-[#1E1E22] border border-white/10 rounded-2xl p-10 text-center space-y-3">
                <Package size={32} className="mx-auto text-[#FFD60A]" />
                <div className="font-bold text-lg">No listings yet</div>
                <p className="text-sm text-white/60">Create your first listing with at least 3 photos.</p>
                <button onClick={() => setTab('add')} className="px-5 py-2.5 rounded-full bg-[#FFD60A] text-[#141416] text-sm font-bold">
                  Create Listing
                </button>
              </div>
            ) : (
              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
                {shop.listings.map((l) => (
                  <div key={l.id} className="bg-[#1E1E22] border border-white/10 rounded-2xl overflow-hidden flex flex-col">
                    <div className="h-44 bg-[#27272C] relative">
                      {l.photo ? (
                        <img src={`${API_BASE}${l.photo}`} alt={l.name} className="w-full h-full object-cover" />
                      ) : (
                        <div className="w-full h-full grid place-items-center text-white/30"><Package size={36} /></div>
                      )}
                      <span className="absolute top-3 left-3 px-2.5 py-1 rounded-full bg-black/70 text-xs font-bold uppercase">
                        {l.status}
                      </span>
                      {l.boost && (
                        <span className="absolute top-3 right-3 px-2.5 py-1 rounded-full bg-[#FFD60A] text-[#141416] text-xs font-bold uppercase">
                          Boost: {l.boost.status}
                        </span>
                      )}
                    </div>
                    <div className="p-4 flex-1 flex flex-col justify-between gap-3">
                      <div>
                        <div className="font-bold text-lg text-[#FFD60A]">K{l.price}</div>
                        <div className="font-bold">{l.name}</div>
                        <div className="text-xs text-white/50">{l.category}</div>
                      </div>
                      <div className="flex flex-wrap gap-2">
                        {l.status === 'available' && (
                          <button
                            onClick={() => updateStatus(l.id, 'sold')}
                            className="inline-flex items-center gap-1 px-3 py-1.5 rounded-full bg-white/10 text-xs font-bold hover:bg-white/20"
                          >
                            <CheckCircle2 size={13} /> Mark sold
                          </button>
                        )}
                        {l.status === 'sold' && (
                          <button
                            onClick={() => updateStatus(l.id, 'available')}
                            className="px-3 py-1.5 rounded-full bg-white/10 text-xs font-bold hover:bg-white/20"
                          >
                            Mark available
                          </button>
                        )}
                        {l.status === 'available' && !l.boost && (
                          <button
                            onClick={() => setBoostListing(l)}
                            className="inline-flex items-center gap-1 px-3 py-1.5 rounded-full bg-[#FFD60A]/20 text-[#FFD60A] text-xs font-bold"
                          >
                            <Bolt size={13} /> Boost
                          </button>
                        )}
                        <button
                          onClick={() => updateStatus(l.id, 'deleted')}
                          className="inline-flex items-center gap-1 px-3 py-1.5 rounded-full bg-red-500/15 text-red-300 text-xs font-bold ml-auto"
                        >
                          <Trash2 size={13} /> Delete
                        </button>
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        {tab === 'add' && (
          <form onSubmit={handleCreateListing} className="max-w-xl bg-[#1E1E22] border border-white/10 rounded-2xl p-6 space-y-4">
            <div>
              <label className="block text-xs text-white/60 mb-1">Photos (minimum 3 JPG/PNG)</label>
              <label className="flex items-center justify-center gap-2 border border-dashed border-white/20 rounded-2xl p-6 cursor-pointer hover:border-[#FFD60A]">
                <Upload size={18} className="text-[#FFD60A]" />
                <span className="text-sm">{photos.length > 0 ? `${photos.length} photos selected` : 'Choose at least 3 photos'}</span>
                <input
                  type="file"
                  accept="image/*"
                  multiple
                  className="hidden"
                  onChange={(e) => setPhotos(Array.from(e.target.files || []))}
                />
              </label>
            </div>
            <input
              className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
              placeholder="Product name"
              value={name}
              onChange={(e) => setName(e.target.value)}
              required
            />
            <div className="grid grid-cols-2 gap-3">
              <input
                type="number"
                min="1"
                step="0.01"
                className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
                placeholder="Price (K)"
                value={price}
                onChange={(e) => setPrice(e.target.value)}
                required
              />
              <select
                className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
                value={category}
                onChange={(e) => setCategory(e.target.value)}
              >
                {CATEGORIES.map((c) => (
                  <option key={c} value={c}>{c}</option>
                ))}
              </select>
            </div>
            <textarea
              rows={4}
              className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
              placeholder="Description (condition, size, meetup area)"
              value={description}
              onChange={(e) => setDescription(e.target.value)}
            />
            <button
              disabled={posting}
              className="w-full rounded-full bg-[#FFD60A] text-[#141416] font-bold py-3 disabled:opacity-50"
            >
              {posting ? 'Uploading & submitting...' : 'Post listing'}
            </button>
          </form>
        )}

        {tab === 'chats' && (
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4 h-[70vh]">
            <div className="bg-[#1E1E22] border border-white/10 rounded-2xl overflow-y-auto divide-y divide-white/10">
              {chats.length === 0 ? (
                <div className="p-6 text-sm text-white/50">No buyer messages yet.</div>
              ) : (
                chats.map((c) => (
                  <button
                    key={c.id}
                    onClick={() => openChat(c)}
                    className={`w-full text-left p-4 hover:bg-white/5 ${
                      activeChat?.id === c.id ? 'bg-white/10' : ''
                    }`}
                  >
                    <div className="font-bold">@{c.username}</div>
                    <div className="text-xs text-white/60 truncate">{c.last}</div>
                  </button>
                ))
              )}
            </div>

            <div className="md:col-span-2 bg-[#1E1E22] border border-white/10 rounded-2xl flex flex-col overflow-hidden">
              {!activeChat ? (
                <div className="flex-1 grid place-items-center text-sm text-white/50">Select a conversation</div>
              ) : (
                <>
                  <div className="px-4 py-3 border-b border-white/10 font-bold">@{activeChat.username}</div>
                  <div className="flex-1 p-4 space-y-2 overflow-y-auto">
                    {messages.map((m, i) => (
                      <div
                        key={i}
                        className={`max-w-[75%] px-4 py-2.5 rounded-2xl text-sm ${
                          m.mine ? 'ml-auto bg-[#FFD60A] text-[#141416] font-semibold' : 'bg-[#27272C] text-white'
                        }`}
                      >
                        {m.text}
                      </div>
                    ))}
                  </div>
                  <form onSubmit={handleSendReply} className="p-3 border-t border-white/10 flex gap-2">
                    <input
                      className="flex-1 rounded-full bg-[#27272C] px-4 py-2.5 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
                      placeholder="Reply to buyer..."
                      value={replyText}
                      onChange={(e) => setReplyText(e.target.value)}
                    />
                    <button className="px-4 py-2.5 rounded-full bg-[#FFD60A] text-[#141416] font-bold inline-flex items-center gap-1">
                      <Send size={15} /> Send
                    </button>
                  </form>
                </>
              )}
            </div>
          </div>
        )}

        {tab === 'verify' && (
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 max-w-4xl">
            <form onSubmit={handleAreaSave} className="bg-[#1E1E22] border border-white/10 rounded-2xl p-6 space-y-4">
              <h3 className="font-bold text-lg">Shop Area</h3>
              <input
                className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
                value={area}
                onChange={(e) => setArea(e.target.value)}
                placeholder="e.g. Matero, Lusaka"
                required
              />
              <button className="px-5 py-2.5 rounded-full bg-[#FFD60A] text-[#141416] text-sm font-bold">
                Update Area
              </button>
            </form>

            <form onSubmit={handleVerificationSubmit} className="bg-[#1E1E22] border border-white/10 rounded-2xl p-6 space-y-4">
              <h3 className="font-bold text-lg">Seller Verification (Selfie & NRC)</h3>
              <p className="text-xs text-white/60">
                Status: <span className="font-bold text-[#FFD60A]">{seller.verified ? 'Verified' : 'Not verified'}</span>. ID photos are encrypted and stored privately.
              </p>
              <label className="block text-xs text-white/70">
                Selfie photo
                <input type="file" accept="image/*" className="mt-1 block w-full text-xs" onChange={(e) => setSelfieFile(e.target.files?.[0] ?? null)} />
              </label>
              <label className="block text-xs text-white/70">
                NRC photo
                <input type="file" accept="image/*" className="mt-1 block w-full text-xs" onChange={(e) => setNrcFile(e.target.files?.[0] ?? null)} />
              </label>
              <button className="px-5 py-2.5 rounded-full bg-[#FFD60A] text-[#141416] text-sm font-bold">
                Submit for Review
              </button>
            </form>
          </div>
        )}
      </main>

      {boostListing && (
        <div className="fixed inset-0 bg-black/80 z-50 flex items-center justify-center p-6">
          <form onSubmit={handleBoostSubmit} className="max-w-md w-full bg-[#1E1E22] border border-white/10 rounded-2xl p-6 space-y-4">
            <h3 className="font-bold text-lg">Boost "{boostListing.name}"</h3>
            <div className="flex gap-2">
              {([3, 7, 14] as const).map((d) => (
                <button
                  type="button"
                  key={d}
                  onClick={() => setBoostDays(d)}
                  className={`flex-1 py-2 rounded-xl text-xs font-bold ${
                    boostDays === d ? 'bg-[#FFD60A] text-[#141416]' : 'bg-[#27272C] text-white/75'
                  }`}
                >
                  {d} days • K{d === 3 ? 50 : d === 7 ? 100 : 180}
                </button>
              ))}
            </div>
            <p className="text-xs text-white/60">Pay via MTN MoMo or Airtel Money, then enter your transaction ID below.</p>
            <input
              className="w-full rounded-2xl bg-[#27272C] px-4 py-3 text-sm outline-none focus:ring-2 focus:ring-[#FFD60A]"
              placeholder="Transaction ID"
              value={boostRef}
              onChange={(e) => setBoostRef(e.target.value)}
              required
            />
            <div className="flex justify-end gap-2">
              <button type="button" onClick={() => setBoostListing(null)} className="px-4 py-2 rounded-full bg-white/10 text-sm">Cancel</button>
              <button className="px-4 py-2 rounded-full bg-[#FFD60A] text-[#141416] text-sm font-bold">Submit Boost</button>
            </div>
          </form>
        </div>
      )}
    </div>
  );
}

function Stat({ label, value, highlight = false }: { label: string; value: string | number; highlight?: boolean }) {
  return (
    <div className="bg-[#1E1E22] border border-white/10 rounded-2xl p-4">
      <div className="text-xs text-white/60">{label}</div>
      <div className={`text-2xl font-extrabold mt-1 ${highlight ? 'text-[#FFD60A]' : 'text-white'}`}>{value}</div>
    </div>
  );
}

export default App;
