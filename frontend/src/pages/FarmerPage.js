import { useState, useEffect } from 'react';
import QRCode from 'react-qr-code';
import { registerProduce, getBatch, getVerificationRecord, getFarmerBatches, getProduceRegistryContract } from '../services/blockchain';
import StatusBadge from '../components/StatusBadge';

const CROP_TYPES = ['Maize', 'Soya', 'Wheat', 'Groundnuts', 'Cotton', 'Tobacco', 'Sunflower', 'Sorghum', 'Rice', 'Cassava', 'Other'];
const PROVINCES  = ['Lusaka', 'Copperbelt', 'Central', 'Eastern', 'Western', 'Northern', 'Southern', 'Luapula', 'Muchinga', 'North-Western', 'Other'];

export default function FarmerPage({ wallet, onLogout }) {
  const [page,       setPage]       = useState('overview');
  const [batches,    setBatches]    = useState([]);
  const [loadingBatches, setLoadingBatches] = useState(true);
  const [form,       setForm]       = useState({ batchId: '', farmerName: '', cropType: '', cropTypeOther: '', quantity: '', province: '', provinceOther: '', inputsUsed: '' });
  const [lookupId,   setLookupId]   = useState('');
  const [batch,      setBatch]      = useState(null);
  const [verifyData, setVerifyData] = useState(null);
  const [showModal,  setShowModal]  = useState(false);
  const [message,    setMessage]    = useState('');
  const [isError,    setIsError]    = useState(false);
  const [loading,    setLoading]    = useState(false);
  const [registered, setRegistered] = useState(false);

  // QR code encodes tracking URL so scanning opens the page directly
  const trackingUrl = batch ? `${window.location.origin}/tracking/${batch.batchId}` : '';

  useEffect(() => {
    const loadBatches = async () => {
      setLoadingBatches(true);
      try {
        const ids = await getFarmerBatches(wallet);
        const loaded = await Promise.all(ids.map(id => getBatch(id).catch(() => null)));
        setBatches(loaded.filter(Boolean));
      } catch (e) {
        setBatches([]);
      }
      setLoadingBatches(false);
    };
    loadBatches();

    // Listen for new ProduceRegistered events from THIS farmer in real time
    let contractRef = null;
    const listen = async () => {
      try {
        const contract = getProduceRegistryContract();
        contractRef = contract;
        contract.on('ProduceRegistered', async (batchId, farmer) => {
          // Only add if this farmer registered it
          if (farmer.toLowerCase() !== wallet.toLowerCase()) return;
          const newBatch = await getBatch(batchId).catch(() => null);
          if (newBatch) {
            setBatches(prev => prev.find(b => b.batchId === newBatch.batchId) ? prev : [...prev, newBatch]);
          }
        });
      } catch (e) {
        console.error('Event listener error:', e);
      }
    };
    listen();

    return () => {
      if (contractRef) contractRef.removeAllListeners('ProduceRegistered');
    };
  }, [wallet]);

  const totalBatches    = batches.length;
  const pendingBatches  = batches.filter(b => b.status === 'Pending').length;
  const verifiedBatches = batches.filter(b => b.status === 'Verified' || b.status === 'Paid').length;
  const paidBatches     = batches.filter(b => b.status === 'Paid').length;

  const effectiveCrop     = form.cropType === 'Other' ? form.cropTypeOther : form.cropType;
  const effectiveProvince = form.province === 'Other' ? form.provinceOther : form.province;

  const handleRegister = async () => {
    if (!form.batchId || !effectiveCrop || !form.quantity || !effectiveProvince) {
      setMessage('Please fill in all required fields'); setIsError(true); return;
    }
    setLoading(true); setMessage(''); setRegistered(false);
    try {
      const result = await registerProduce(
        form.batchId, effectiveCrop, effectiveProvince,
        form.inputsUsed, parseInt(form.quantity), ''
      );
      setMessage('Produce registered successfully! TX: ' + result.transactionHash.substring(0, 20) + '...');
      setIsError(false); setRegistered(true);
      const newBatch = { batchId: form.batchId, cropType: effectiveCrop, quantity: form.quantity, gpsCoordinates: effectiveProvince, status: 'Pending', farmer: wallet };
      setBatches(prev => [...prev, newBatch]);
      setForm({ batchId: '', farmerName: '', cropType: '', cropTypeOther: '', quantity: '', province: '', provinceOther: '', inputsUsed: '' });
    } catch (e) {
      setMessage('Error: ' + (e.reason || e.message)); setIsError(true); setRegistered(false);
    }
    setLoading(false);
  };

  const handleLookup = async () => {
    if (!lookupId) return;
    setLoading(true); setBatch(null); setVerifyData(null); setMessage(''); setIsError(false);
    try {
      const result = await getBatch(lookupId);
      setBatch(result);
      setBatches(prev => prev.find(b => b.batchId === result.batchId)
        ? prev.map(b => b.batchId === result.batchId ? result : b)
        : [...prev, result]);
      try { const v = await getVerificationRecord(lookupId); setVerifyData(v); } catch (e) {}
    } catch (e) {
      setMessage('Batch not found.'); setIsError(true);
    }
    setLoading(false);
  };

  const handleBatchClick = async (b) => {
    setLookupId(b.batchId);
    setLoading(true); setBatch(null); setVerifyData(null); setMessage(''); setIsError(false);
    try {
      const result = await getBatch(b.batchId);
      setBatch(result);
      setBatches(prev => prev.map(x => x.batchId === result.batchId ? result : x));
      try { const v = await getVerificationRecord(b.batchId); setVerifyData(v); } catch (e) {}
    } catch (e) {}
    setLoading(false);
    setPage('batches');
  };

  const formatTime = (ts) => {
    try { const n = parseInt(ts); if (!n) return 'Not yet'; return new Date(n * 1000).toLocaleString(); } catch { return 'Unknown'; }
  };
  const formatAddr = (addr) => {
    if (!addr || addr.length < 10) return addr;
    return addr.substring(0, 10) + '...' + addr.substring(addr.length - 6);
  };
  const cropIcon = (crop) => {
    if (!crop) return '🌾';
    const c = crop.toLowerCase();
    if (c.includes('maize') || c.includes('corn')) return '🌽';
    if (c.includes('soya') || c.includes('soy'))   return '🌿';
    if (c.includes('ground') || c.includes('nut')) return '🥜';
    if (c.includes('wheat'))  return '🌾';
    if (c.includes('cotton')) return '🌸';
    if (c.includes('rice'))   return '🍚';
    return '🌱';
  };

  const sidebarItem = (id, icon, label) => (
    <div
      onClick={() => { setPage(id); setMessage(''); setBatch(null); setRegistered(false); }}
      style={{ display: 'flex', alignItems: 'center', gap: '10px', padding: '12px 16px', borderRadius: '10px', cursor: 'pointer', marginBottom: '4px', background: page === id ? '#1F3864' : 'transparent', color: page === id ? 'white' : '#374151', fontWeight: page === id ? '600' : '400', fontSize: '14px' }}
    >
      <span style={{ fontSize: '18px' }}>{icon}</span>{label}
    </div>
  );

  const statCard = (value, label, sub, color, bg) => (
    <div style={{ background: bg || 'white', borderRadius: '16px', padding: '24px', boxShadow: '0 2px 12px rgba(0,0,0,0.06)', flex: 1, minWidth: '120px' }}>
      <div style={{ fontSize: '32px', fontWeight: 'bold', color: color || '#1F3864' }}>
        {loadingBatches ? <span style={{ fontSize: '20px', color: '#9CA3AF' }}>...</span> : value}
      </div>
      <div style={{ fontSize: '14px', fontWeight: '600', color: color || '#1F3864', marginTop: '4px' }}>{label}</div>
      <div style={{ fontSize: '12px', color: '#9CA3AF', marginTop: '2px' }}>{sub}</div>
    </div>
  );

  const inputStyle = {
    width: '100%', padding: '11px 14px', border: '1.5px solid #E5E7EB',
    borderRadius: '10px', fontSize: '14px', boxSizing: 'border-box',
    marginBottom: '12px', outline: 'none', background: 'white',
  };

  return (
    <div style={{ display: 'flex', minHeight: '100vh', background: '#F8FAFC' }}>

      {/* Sidebar */}
      <div style={{ width: '240px', background: 'white', borderRight: '1px solid #E5E7EB', padding: '24px 16px', display: 'flex', flexDirection: 'column', flexShrink: 0 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '8px', padding: '0 8px' }}>
          <div style={{ width: '36px', height: '36px', background: '#1F3864', borderRadius: '10px', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '20px' }}>🌾</div>
          <div>
            <div style={{ fontWeight: 'bold', fontSize: '15px', color: '#1F3864' }}>AgriChain</div>
            <div style={{ fontSize: '11px', color: '#9CA3AF' }}>Farmer Portal</div>
          </div>
        </div>
        <div style={{ fontSize: '11px', fontWeight: '600', color: '#9CA3AF', padding: '16px 8px 8px', letterSpacing: '0.05em' }}>MENU</div>
        {sidebarItem('overview', '📊', 'Overview')}
        {sidebarItem('register', '➕', 'Register')}
        {sidebarItem('batches',  '📦', 'My Batches')}
        <div style={{ flex: 1 }} />
        <div onClick={onLogout} style={{ display: 'flex', alignItems: 'center', gap: '10px', padding: '12px 16px', borderRadius: '10px', cursor: 'pointer', color: '#DC2626', background: '#FEF2F2', fontSize: '14px', fontWeight: '600', marginBottom: '12px' }}>
          <span>🚪</span> Logout
        </div>
        <div style={{ background: '#F0FDF4', border: '1px solid #BBF7D0', borderRadius: '10px', padding: '10px 12px' }}>
          <div style={{ fontSize: '11px', fontWeight: '600', color: '#16A34A', marginBottom: '4px' }}>CONNECTED WALLET</div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
            <div style={{ width: '8px', height: '8px', background: '#16A34A', borderRadius: '50%' }}></div>
            <div style={{ fontFamily: 'monospace', fontSize: '12px', color: '#111827' }}>{wallet.substring(0, 6) + '...' + wallet.substring(wallet.length - 4)}</div>
          </div>
          <div style={{ fontSize: '11px', color: '#6B7280', marginTop: '2px' }}>Farmer Role · Hardhat</div>
        </div>
      </div>

      {/* Main content */}
      <div style={{ flex: 1, padding: '32px', overflowY: 'auto' }}>

        {/* ── OVERVIEW ── */}
        {page === 'overview' && (
          <div>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '8px' }}>
              <div>
                <h1 style={{ margin: 0, fontSize: '28px', fontWeight: 'bold', color: '#111827' }}>Dashboard</h1>
                <p style={{ margin: '4px 0 0', color: '#6B7280', fontSize: '14px' }}>Track your produce and registration progress</p>
              </div>
              <button onClick={() => setPage('register')} style={{ padding: '10px 20px', background: '#1F3864', color: 'white', border: 'none', borderRadius: '10px', cursor: 'pointer', fontWeight: '600', fontSize: '14px' }}>
                ＋ Register Batch
              </button>
            </div>

            <div style={{ display: 'inline-flex', alignItems: 'center', gap: '6px', background: '#F0FDF4', border: '1px solid #BBF7D0', borderRadius: '20px', padding: '6px 14px', fontSize: '13px', color: '#16A34A', fontWeight: '500', marginBottom: '24px' }}>
              <div style={{ width: '8px', height: '8px', background: '#16A34A', borderRadius: '50%' }}></div>
              Blockchain Connected · Hardhat Local
            </div>

            <div style={{ display: 'flex', gap: '16px', marginBottom: '32px', flexWrap: 'wrap' }}>
              {statCard(totalBatches,    'Total Batches', 'All time',         'white',   '#1F3864')}
              {statCard(pendingBatches,  'Pending',       'Awaiting review',  '#D97706', 'white')}
              {statCard(verifiedBatches, 'Verified',      'Approved batches', '#16A34A', 'white')}
              {statCard(paidBatches,     'Payments',      'Released to you',  '#6B7280', 'white')}
            </div>

            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <h2 style={{ margin: 0, fontSize: '18px', fontWeight: '600', color: '#111827' }}>Recent Batches</h2>
              <span onClick={() => setPage('batches')} style={{ color: '#1F3864', fontSize: '14px', cursor: 'pointer', fontWeight: '500' }}>View All</span>
            </div>

            {loadingBatches ? (
              <div style={{ background: 'white', borderRadius: '16px', padding: '40px', textAlign: 'center', boxShadow: '0 2px 12px rgba(0,0,0,0.06)' }}>
                <div style={{ fontSize: '24px', marginBottom: '8px' }}>⏳</div>
                <p style={{ color: '#6B7280', margin: 0 }}>Loading your batches from blockchain...</p>
              </div>
            ) : batches.length === 0 ? (
              <div style={{ background: 'white', borderRadius: '16px', padding: '40px', textAlign: 'center', boxShadow: '0 2px 12px rgba(0,0,0,0.06)' }}>
                <div style={{ fontSize: '40px', marginBottom: '12px' }}>🌱</div>
                <p style={{ color: '#6B7280', margin: 0 }}>No batches registered yet. Click Register Batch to get started.</p>
              </div>
            ) : (
              <div style={{ background: 'white', borderRadius: '16px', boxShadow: '0 2px 12px rgba(0,0,0,0.06)', overflow: 'hidden' }}>
                {batches.slice(-5).reverse().map((b, i) => (
                  <div key={i} onClick={() => handleBatchClick(b)} style={{ display: 'flex', alignItems: 'center', padding: '16px 20px', borderBottom: i < Math.min(batches.length, 5) - 1 ? '1px solid #F3F4F6' : 'none', cursor: 'pointer' }}>
                    <div style={{ width: '40px', height: '40px', background: '#F0FDF4', borderRadius: '10px', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '20px', marginRight: '14px' }}>
                      {cropIcon(b.cropType)}
                    </div>
                    <div style={{ flex: 1 }}>
                      <div style={{ fontWeight: '600', fontSize: '14px', color: '#111827' }}>{b.cropType}</div>
                      <div style={{ fontSize: '12px', color: '#6B7280' }}>{b.quantity} kg · {b.gpsCoordinates || b.province}</div>
                      <div style={{ fontSize: '11px', color: '#9CA3AF' }}>{b.batchId}</div>
                    </div>
                    <StatusBadge status={b.status} />
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        {/* ── REGISTER ── */}
        {page === 'register' && (
          <div style={{ maxWidth: '600px' }}>
            <h1 style={{ margin: '0 0 4px', fontSize: '28px', fontWeight: 'bold', color: '#111827' }}>Register Produce</h1>
            <p style={{ margin: '0 0 28px', color: '#6B7280', fontSize: '14px' }}>Enter batch details and submit them to the blockchain</p>

            <div style={{ background: 'white', borderRadius: '16px', boxShadow: '0 2px 12px rgba(0,0,0,0.06)', overflow: 'hidden' }}>
              <div style={{ background: '#1F3864', padding: '20px 24px', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <div>
                  <div style={{ color: 'white', fontWeight: '600', fontSize: '16px' }}>New Produce Batch</div>
                  <div style={{ color: 'rgba(255,255,255,0.6)', fontSize: '13px', marginTop: '2px' }}>Fields marked * are required</div>
                </div>
                <div style={{ background: 'rgba(255,255,255,0.15)', borderRadius: '8px', padding: '4px 12px', fontSize: '12px', color: 'white' }}>keccak256</div>
              </div>

              <div style={{ padding: '24px' }}>
                <div style={{ background: '#FFF8E1', border: '1px solid #F0A500', borderRadius: '10px', padding: '12px', marginBottom: '20px', fontSize: '13px', color: '#7A5C00' }}>
                  🦊 MetaMask will ask you to sign the transaction. Make sure MetaMask is open and unlocked.
                </div>

                <div style={{ fontSize: '11px', fontWeight: '600', color: '#6B7280', letterSpacing: '0.05em', marginBottom: '12px' }}>FARMER DETAILS</div>

                <label style={{ fontSize: '13px', fontWeight: '500', color: '#374151', display: 'block', marginBottom: '4px' }}>Farmer Name</label>
                <input style={inputStyle} placeholder="e.g. John Banda" value={form.farmerName} onChange={e => setForm({...form, farmerName: e.target.value})} />

                <label style={{ fontSize: '13px', fontWeight: '500', color: '#374151', display: 'block', marginBottom: '4px' }}>Batch ID *</label>
                <input style={inputStyle} placeholder="e.g. ZMB-MAIZE-2026-001" value={form.batchId} onChange={e => setForm({...form, batchId: e.target.value})} />

                <label style={{ fontSize: '13px', fontWeight: '500', color: '#374151', display: 'block', marginBottom: '4px' }}>Crop Type *</label>
                <select style={inputStyle} value={form.cropType} onChange={e => setForm({...form, cropType: e.target.value})}>
                  <option value="">Select crop type</option>
                  {CROP_TYPES.map(c => <option key={c} value={c}>{c}</option>)}
                </select>
                {form.cropType === 'Other' && (
                  <input style={inputStyle} placeholder="Enter crop type" value={form.cropTypeOther} onChange={e => setForm({...form, cropTypeOther: e.target.value})} />
                )}

                <label style={{ fontSize: '13px', fontWeight: '500', color: '#374151', display: 'block', marginBottom: '4px' }}>Quantity (kg) *</label>
                <input style={inputStyle} placeholder="e.g. 500" type="number" value={form.quantity} onChange={e => setForm({...form, quantity: e.target.value})} />

                <label style={{ fontSize: '13px', fontWeight: '500', color: '#374151', display: 'block', marginBottom: '4px' }}>Origin Province *</label>
                <select style={inputStyle} value={form.province} onChange={e => setForm({...form, province: e.target.value})}>
                  <option value="">Select province</option>
                  {PROVINCES.map(p => <option key={p} value={p}>{p}</option>)}
                </select>
                {form.province === 'Other' && (
                  <input style={inputStyle} placeholder="Enter province or location" value={form.provinceOther} onChange={e => setForm({...form, provinceOther: e.target.value})} />
                )}

                <label style={{ fontSize: '13px', fontWeight: '500', color: '#374151', display: 'block', marginBottom: '4px' }}>Inputs Used</label>
                <input style={inputStyle} placeholder="e.g. CAN Fertilizer, Glyphosate" value={form.inputsUsed} onChange={e => setForm({...form, inputsUsed: e.target.value})} />

                {message && (
                  <div style={{ background: isError ? '#FEE2E2' : '#DCFCE7', border: `1px solid ${isError ? '#DC2626' : '#16A34A'}`, borderRadius: '8px', padding: '10px', color: isError ? '#DC2626' : '#16A34A', fontSize: '13px', marginBottom: '12px', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                    <span>{message}</span>
                    {isError && <button onClick={() => { setMessage(''); setIsError(false); setRegistered(false); }} style={{ background: 'none', border: '1px solid #DC2626', color: '#DC2626', borderRadius: '6px', padding: '3px 10px', cursor: 'pointer', fontSize: '12px', marginLeft: '8px' }}>Retry</button>}
                  </div>
                )}

                <button
                  onClick={registered ? () => { setRegistered(false); setMessage(''); } : handleRegister}
                  disabled={loading}
                  style={{ width: '100%', padding: '13px', background: loading ? '#9CA3AF' : registered ? '#16A34A' : '#1F3864', color: 'white', border: 'none', borderRadius: '10px', fontSize: '15px', fontWeight: 'bold', cursor: loading ? 'not-allowed' : 'pointer' }}
                >
                  {loading ? '⏳ Waiting for MetaMask signature...' : registered ? '✅ Registered — Register Another?' : '⬆ Submit to Blockchain'}
                </button>
              </div>
            </div>
          </div>
        )}

        {/* ── MY BATCHES ── */}
        {page === 'batches' && (
          <div>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '24px' }}>
              <div>
                <h1 style={{ margin: 0, fontSize: '28px', fontWeight: 'bold', color: '#111827' }}>My Batches</h1>
                <p style={{ margin: '4px 0 0', color: '#6B7280', fontSize: '14px' }}>
                  {loadingBatches ? 'Loading from blockchain...' : `${totalBatches} total · ${pendingBatches} pending`}
                </p>
              </div>
              <button onClick={() => setPage('register')} style={{ padding: '10px 20px', background: '#1F3864', color: 'white', border: 'none', borderRadius: '10px', cursor: 'pointer', fontWeight: '600', fontSize: '14px' }}>
                ＋ New
              </button>
            </div>

            {/* Lookup */}
            <div style={{ background: 'white', borderRadius: '16px', padding: '20px', boxShadow: '0 2px 12px rgba(0,0,0,0.06)', marginBottom: '20px' }}>
              <div style={{ fontSize: '13px', fontWeight: '500', color: '#374151', marginBottom: '8px' }}>Look up any batch by ID</div>
              <div style={{ display: 'flex', gap: '8px' }}>
                <input
                  style={{ ...inputStyle, marginBottom: 0, flex: 1 }}
                  placeholder="Enter Batch ID"
                  value={lookupId}
                  onChange={e => setLookupId(e.target.value)}
                  onKeyDown={e => e.key === 'Enter' && handleLookup()}
                />
                <button onClick={handleLookup} disabled={loading} style={{ padding: '11px 20px', background: '#1F3864', color: 'white', border: 'none', borderRadius: '10px', cursor: 'pointer', fontWeight: 'bold' }}>
                  {loading ? '...' : 'Search'}
                </button>
              </div>
              {!batch && isError && message && (
                <div style={{ background: '#FEE2E2', border: '1px solid #DC2626', borderRadius: '8px', padding: '10px', color: '#DC2626', fontSize: '13px', marginTop: '12px' }}>{message}</div>
              )}
              {batch && (
                <div style={{ marginTop: '16px', borderTop: '1px solid #F3F4F6', paddingTop: '16px' }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '12px' }}>
                    <strong style={{ color: '#1F3864' }}>{batch.batchId}</strong>
                    <StatusBadge status={batch.status} />
                  </div>
                  {[['Crop', batch.cropType], ['Quantity', batch.quantity + ' kg'], ['GPS', batch.gpsCoordinates], ['Inputs', batch.inputsUsed], ['Farmer', batch.farmer]].map(([k, v]) => (
                    <div key={k} style={{ display: 'flex', marginBottom: '8px', fontSize: '14px' }}>
                      <span style={{ color: '#6B7280', width: '80px', flexShrink: 0 }}>{k}</span>
                      <span style={{ color: '#111827', fontWeight: '600', wordBreak: 'break-all' }}>{v}</span>
                    </div>
                  ))}
                  <button onClick={() => setShowModal(true)} style={{ marginTop: '12px', width: '100%', padding: '10px', background: 'white', color: '#1F3864', border: '1.5px solid #1F3864', borderRadius: '10px', cursor: 'pointer', fontWeight: '600' }}>
                    📱 View QR Code and Tracking
                  </button>
                </div>
              )}
            </div>

            {/* Batch list */}
            {loadingBatches ? (
              <div style={{ background: 'white', borderRadius: '16px', padding: '40px', textAlign: 'center', boxShadow: '0 2px 12px rgba(0,0,0,0.06)' }}>
                <div style={{ fontSize: '24px', marginBottom: '8px' }}>⏳</div>
                <p style={{ color: '#6B7280', margin: 0 }}>Loading your batches from blockchain...</p>
              </div>
            ) : batches.length === 0 ? (
              <div style={{ background: 'white', borderRadius: '16px', padding: '40px', textAlign: 'center', boxShadow: '0 2px 12px rgba(0,0,0,0.06)' }}>
                <div style={{ fontSize: '40px', marginBottom: '12px' }}>📦</div>
                <p style={{ color: '#6B7280', margin: 0 }}>No batches found on blockchain for your wallet. Register your first batch above.</p>
              </div>
            ) : (
              <div style={{ background: 'white', borderRadius: '16px', boxShadow: '0 2px 12px rgba(0,0,0,0.06)', overflow: 'hidden' }}>
                {batches.map((b, i) => (
                  <div
                    key={i}
                    onClick={() => handleBatchClick(b)}
                    style={{ display: 'flex', alignItems: 'center', padding: '16px 20px', borderBottom: i < batches.length - 1 ? '1px solid #F3F4F6' : 'none', cursor: 'pointer', background: batch?.batchId === b.batchId ? '#F0F7FF' : 'white' }}
                  >
                    <div style={{ width: '40px', height: '40px', background: '#F0FDF4', borderRadius: '10px', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '20px', marginRight: '14px' }}>
                      {cropIcon(b.cropType)}
                    </div>
                    <div style={{ flex: 1 }}>
                      <div style={{ fontWeight: '600', fontSize: '14px', color: '#111827' }}>{b.cropType}</div>
                      <div style={{ fontSize: '12px', color: '#6B7280' }}>{b.quantity} kg · {b.gpsCoordinates || b.province}</div>
                      <div style={{ fontSize: '11px', color: '#9CA3AF' }}>{b.batchId}</div>
                    </div>
                    <StatusBadge status={b.status} />
                  </div>
                ))}
              </div>
            )}
          </div>
        )}
      </div>

      {/* QR Modal */}
      {showModal && batch && (
        <div onClick={() => setShowModal(false)} style={{ position: 'fixed', top: 0, left: 0, right: 0, bottom: 0, background: 'rgba(0,0,0,0.6)', zIndex: 1000, display: 'flex', alignItems: 'center', justifyContent: 'center', padding: '20px' }}>
          <div onClick={e => e.stopPropagation()} style={{ background: 'white', borderRadius: '20px', padding: '28px', maxWidth: '480px', width: '100%', maxHeight: '85vh', overflowY: 'auto' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '20px' }}>
              <strong style={{ color: '#1F3864', fontSize: '16px' }}>📱 Track and Verify</strong>
              <button onClick={() => setShowModal(false)} style={{ background: '#F3F4F6', border: 'none', borderRadius: '50%', width: '32px', height: '32px', cursor: 'pointer', fontSize: '16px', color: '#6B7280' }}>✕</button>
            </div>

            {/* QR Code — encodes tracking URL */}
            <div style={{ textAlign: 'center', marginBottom: '20px' }}>
              <div style={{ display: 'inline-block', padding: '16px', background: 'white', borderRadius: '12px', boxShadow: '0 2px 12px rgba(0,0,0,0.1)' }}>
                <QRCode value={trackingUrl} size={160} fgColor="#1F3864" />
              </div>
              <p style={{ color: '#6B7280', fontSize: '12px', margin: '8px 0 2px' }}>Scan to open the tracking page directly</p>
              <p style={{ color: '#9CA3AF', fontSize: '11px', margin: 0, wordBreak: 'break-all', padding: '0 8px' }}>{trackingUrl}</p>
            </div>

            {/* Batch details */}
            <div style={{ background: '#F8FAFC', borderRadius: '12px', padding: '16px', marginBottom: '16px' }}>
              <strong style={{ color: '#1F3864', fontSize: '13px', display: 'block', marginBottom: '10px' }}>📦 Batch Details</strong>
              {[['Batch ID', batch.batchId], ['Crop', batch.cropType], ['Quantity', batch.quantity + ' kg'], ['GPS', batch.gpsCoordinates], ['Farmer', batch.farmer]].map(([k, v]) => (
                <div key={k} style={{ display: 'flex', marginBottom: '6px', fontSize: '13px' }}>
                  <span style={{ color: '#6B7280', width: '80px', flexShrink: 0 }}>{k}</span>
                  <span style={{ color: '#111827', fontWeight: '600', wordBreak: 'break-all' }}>{v}</span>
                </div>
              ))}
              <div style={{ display: 'flex', marginTop: '8px', alignItems: 'center', gap: '8px' }}>
                <span style={{ color: '#6B7280', fontSize: '13px', width: '80px' }}>Status</span>
                <StatusBadge status={batch.status} />
              </div>
            </div>

            {/* Verification status */}
            {verifyData && (
              <div style={{ background: '#F8FAFC', borderRadius: '12px', padding: '16px', marginBottom: '16px' }}>
                <strong style={{ color: '#1F3864', fontSize: '13px', display: 'block', marginBottom: '10px' }}>✅ Verification Status</strong>
                {[['Buyer Quality Approval', verifyData.buyerApproved, verifyData.buyer, verifyData.buyerApprovalTime], ['Exporter Confirmation', verifyData.exporterConfirmed, verifyData.exporter, verifyData.exporterConfirmTime]].map(([label, done, addr, time]) => (
                  <div key={label} style={{ display: 'flex', alignItems: 'flex-start', gap: '10px', marginBottom: '10px' }}>
                    <span style={{ fontSize: '18px' }}>{done ? '✅' : '⭕'}</span>
                    <div>
                      <div style={{ fontWeight: '600', fontSize: '13px', color: done ? '#111827' : '#6B7280' }}>{label}</div>
                      {done && <><div style={{ fontSize: '11px', color: '#6B7280', fontFamily: 'monospace' }}>{formatAddr(addr)}</div><div style={{ fontSize: '11px', color: '#9CA3AF' }}>{formatTime(time)}</div></>}
                    </div>
                  </div>
                ))}
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px', fontWeight: 'bold', fontSize: '13px', color: verifyData.isFullyVerified ? '#16A34A' : '#F59E0B', background: verifyData.isFullyVerified ? '#DCFCE7' : '#FFF8E1', border: `1px solid ${verifyData.isFullyVerified ? '#16A34A' : '#F0A500'}`, borderRadius: '8px', padding: '10px' }}>
                  {verifyData.isFullyVerified ? '✅ Fully Verified — Payment Released' : '⏳ Awaiting Full Verification'}
                </div>
              </div>
            )}

            {/* Open tracking page button */}
            <button
              onClick={() => window.open(trackingUrl, '_blank')}
              style={{ width: '100%', padding: '12px', background: '#F8FAFC', color: '#1F3864', border: '1.5px solid #1F3864', borderRadius: '10px', cursor: 'pointer', fontWeight: '600', fontSize: '14px', marginBottom: '8px' }}
            >
              🔗 Open Tracking Page
            </button>
            <button onClick={() => setShowModal(false)} style={{ width: '100%', padding: '12px', background: '#1F3864', color: 'white', border: 'none', borderRadius: '10px', cursor: 'pointer', fontWeight: 'bold', fontSize: '14px' }}>Close</button>
          </div>
        </div>
      )}
    </div>
  );
}