import { useState } from 'react';
import { addFarmer, addBuyer, addExporter, removeFarmer } from '../services/blockchain';

const testAccounts = [
  { label: 'Account #1 — Farmer',   address: '0x70997970C51812dc3A010C7d01b50e0d17dc79C8', role: 'Farmer' },
  { label: 'Account #2 — Buyer',    address: '0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC', role: 'Buyer' },
  { label: 'Account #3 — Exporter', address: '0x90F79bf6EB2c4f870365E785982E1f101E93b906', role: 'Exporter' },
  { label: 'Account #4 — Farmer 2', address: '0x15d34AAf54267DB7D7c367839AAf71A00a2C6A65', role: 'Farmer' },
  { label: 'Account #5 — Buyer 2',  address: '0x9965507D1a55bcC2695C58ba16FB37d819B0A4dc', role: 'Buyer' },
];

export default function AdminPage({ wallet, onLogout }) {
  const [page,     setPage]    = useState('register');
  const [address,  setAddress] = useState('');
  const [role,     setRole]    = useState('Farmer');
  const [message,  setMessage] = useState('');
  const [isError,  setIsError] = useState(false);
  const [loading,  setLoading] = useState(false);
  const [registered, setRegistered] = useState([]);

  const roles = ['Farmer', 'Buyer', 'Exporter'];

  const handleRegister = async () => {
    if (!address.trim()) { setMessage('Please enter a wallet address'); setIsError(true); return; }
    if (!address.startsWith('0x') || address.length !== 42) { setMessage('Please enter a valid Ethereum address (0x...)'); setIsError(true); return; }
    setLoading(true); setMessage('');
    try {
      if (role === 'Farmer')   await addFarmer(address.trim());
      if (role === 'Buyer')    await addBuyer(address.trim());
      if (role === 'Exporter') await addExporter(address.trim());
      setMessage('✅ ' + address.substring(0, 10) + '... registered as ' + role + ' successfully!');
      setIsError(false);
      setRegistered(prev => [...prev, { address: address.trim(), role }]);
      setAddress('');
    } catch (e) {
      setMessage('Error: ' + (e.reason || e.message));
      setIsError(true);
    }
    setLoading(false);
  };

  const handleRemove = async () => {
    if (!address.trim()) { setMessage('Please enter a wallet address to remove'); setIsError(true); return; }
    setLoading(true); setMessage('');
    try {
      await removeFarmer(address.trim());
      setMessage('✅ ' + address.substring(0, 10) + '... removed as Farmer');
      setIsError(false);
      setAddress('');
    } catch (e) {
      setMessage('Error: ' + (e.reason || e.message));
      setIsError(true);
    }
    setLoading(false);
  };

  const sidebarItem = (id, icon, label) => (
    <div
      onClick={() => { setPage(id); setMessage(''); }}
      style={{ display: 'flex', alignItems: 'center', gap: '10px', padding: '12px 16px', borderRadius: '10px', cursor: 'pointer', marginBottom: '4px', background: page === id ? '#1F3864' : 'transparent', color: page === id ? 'white' : '#374151', fontWeight: page === id ? '600' : '400', fontSize: '14px' }}
    >
      <span style={{ fontSize: '18px' }}>{icon}</span>{label}
    </div>
  );

  const inputStyle = {
    width: '100%', padding: '12px 14px', border: '1.5px solid #E5E7EB',
    borderRadius: '10px', fontSize: '14px', fontFamily: 'monospace',
    marginBottom: '12px', boxSizing: 'border-box', outline: 'none',
  };

  return (
    <div style={{ display: 'flex', minHeight: '100vh', background: '#F8FAFC' }}>

      {/* Sidebar */}
      <div style={{ width: '240px', background: 'white', borderRight: '1px solid #E5E7EB', padding: '24px 16px', display: 'flex', flexDirection: 'column', flexShrink: 0 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '8px', padding: '0 8px' }}>
          <div style={{ width: '36px', height: '36px', background: '#1F3864', borderRadius: '10px', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '20px' }}>🌾</div>
          <div>
            <div style={{ fontWeight: 'bold', fontSize: '15px', color: '#1F3864' }}>AgriChain</div>
            <div style={{ fontSize: '11px', color: '#9CA3AF' }}>Admin Portal</div>
          </div>
        </div>

        <div style={{ fontSize: '11px', fontWeight: '600', color: '#9CA3AF', padding: '16px 8px 8px', letterSpacing: '0.05em' }}>MENU</div>
        {sidebarItem('register',  '➕', 'Register User')}
        {sidebarItem('accounts',  '👥', 'Test Accounts')}
        {sidebarItem('activity',  '📋', 'Activity Log')}

        <div style={{ flex: 1 }} />

        <div onClick={onLogout} style={{ display: 'flex', alignItems: 'center', gap: '10px', padding: '12px 16px', borderRadius: '10px', cursor: 'pointer', color: '#DC2626', background: '#FEF2F2', fontSize: '14px', fontWeight: '600', marginBottom: '12px' }}>
          <span>🚪</span> Logout
        </div>

        <div style={{ background: '#EBF3FB', border: '1px solid #2E75B6', borderRadius: '10px', padding: '10px 12px' }}>
          <div style={{ fontSize: '11px', fontWeight: '600', color: '#2E75B6', marginBottom: '4px' }}>CONNECTED WALLET</div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
            <div style={{ width: '8px', height: '8px', background: '#2E75B6', borderRadius: '50%' }}></div>
            <div style={{ fontFamily: 'monospace', fontSize: '12px', color: '#111827' }}>{wallet.substring(0, 6) + '...' + wallet.substring(wallet.length - 4)}</div>
          </div>
          <div style={{ fontSize: '11px', color: '#6B7280', marginTop: '2px' }}>Admin Role · Hardhat</div>
        </div>
      </div>

      {/* Main content */}
      <div style={{ flex: 1, padding: '32px', overflowY: 'auto' }}>

        {/* ── REGISTER USER ── */}
        {page === 'register' && (
          <div style={{ maxWidth: '600px' }}>
            <h1 style={{ margin: '0 0 4px', fontSize: '28px', fontWeight: 'bold', color: '#111827' }}>Register Participant</h1>
            <p style={{ margin: '0 0 28px', color: '#6B7280', fontSize: '14px' }}>Add wallet addresses to the AgriChain platform. Only the contract deployer can do this.</p>

            <div style={{ background: 'white', borderRadius: '16px', overflow: 'hidden', boxShadow: '0 2px 12px rgba(0,0,0,0.06)', marginBottom: '24px' }}>
              {/* Card header */}
              <div style={{ background: '#1F3864', padding: '20px 24px', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <div>
                  <div style={{ color: 'white', fontWeight: '600', fontSize: '16px' }}>New Participant</div>
                  <div style={{ color: 'rgba(255,255,255,0.6)', fontSize: '13px', marginTop: '2px' }}>Select role and enter wallet address</div>
                </div>
                <div style={{ background: 'rgba(255,255,255,0.15)', borderRadius: '8px', padding: '4px 12px', fontSize: '12px', color: 'white' }}>⚙️ Admin</div>
              </div>

              <div style={{ padding: '24px' }}>
                {/* Role selector */}
                <label style={{ fontSize: '13px', fontWeight: '500', color: '#374151', display: 'block', marginBottom: '8px' }}>Select Role</label>
                <div style={{ display: 'flex', gap: '8px', marginBottom: '16px' }}>
                  {roles.map(r => (
                    <button key={r} onClick={() => setRole(r)} style={{ flex: 1, padding: '10px', border: `2px solid ${role === r ? '#1F3864' : '#E5E7EB'}`, borderRadius: '10px', background: role === r ? '#1F3864' : 'white', color: role === r ? 'white' : '#6B7280', cursor: 'pointer', fontWeight: '600', fontSize: '14px' }}>
                      {r === 'Farmer' ? '🌱' : r === 'Buyer' ? '🛒' : '🚢'} {r}
                    </button>
                  ))}
                </div>

                <label style={{ fontSize: '13px', fontWeight: '500', color: '#374151', display: 'block', marginBottom: '4px' }}>Wallet Address</label>
                <input
                  value={address}
                  onChange={e => setAddress(e.target.value)}
                  placeholder="0x..."
                  style={inputStyle}
                />

                {message && (
                  <div style={{ background: isError ? '#FEE2E2' : '#DCFCE7', border: `1px solid ${isError ? '#DC2626' : '#16A34A'}`, borderRadius: '8px', padding: '10px', color: isError ? '#DC2626' : '#16A34A', fontSize: '13px', marginBottom: '12px' }}>
                    {message}
                  </div>
                )}

                <div style={{ display: 'flex', gap: '8px' }}>
                  <button onClick={handleRegister} disabled={loading} style={{ flex: 1, padding: '12px', background: loading ? '#9CA3AF' : '#16A34A', color: 'white', border: 'none', borderRadius: '10px', cursor: loading ? 'not-allowed' : 'pointer', fontWeight: 'bold', fontSize: '14px' }}>
                    {loading ? '⏳ Processing...' : '✅ Register as ' + role}
                  </button>
                  {role === 'Farmer' && (
                    <button onClick={handleRemove} disabled={loading} style={{ padding: '12px 20px', background: '#DC2626', color: 'white', border: 'none', borderRadius: '10px', cursor: 'pointer', fontWeight: 'bold', fontSize: '14px' }}>
                      ✖ Remove
                    </button>
                  )}
                </div>
              </div>
            </div>
          </div>
        )}

        {/* ── TEST ACCOUNTS ── */}
        {page === 'accounts' && (
          <div style={{ maxWidth: '600px' }}>
            <h1 style={{ margin: '0 0 4px', fontSize: '28px', fontWeight: 'bold', color: '#111827' }}>Test Accounts</h1>
            <p style={{ margin: '0 0 24px', color: '#6B7280', fontSize: '14px' }}>Click any account to pre-fill the address and register them quickly.</p>

            <div style={{ background: 'white', borderRadius: '16px', padding: '24px', boxShadow: '0 2px 12px rgba(0,0,0,0.06)' }}>
              <div style={{ background: '#FFF8E1', border: '1px solid #F0A500', borderRadius: '10px', padding: '12px', marginBottom: '20px', fontSize: '13px', color: '#7A5C00' }}>
                🦊 Clicking an account fills the form on the Register tab. Switch to Register tab to submit.
              </div>

              {testAccounts.map((acc) => (
                <div
                  key={acc.address}
                  onClick={() => { setAddress(acc.address); setRole(acc.role); setPage('register'); }}
                  style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', padding: '14px 16px', border: '1.5px solid #E5E7EB', borderRadius: '10px', marginBottom: '8px', cursor: 'pointer', background: address === acc.address ? '#EBF3FB' : 'white', transition: 'all 0.15s' }}
                >
                  <div>
                    <div style={{ fontWeight: '600', fontSize: '13px', color: '#1F3864' }}>{acc.label}</div>
                    <div style={{ fontFamily: 'monospace', fontSize: '12px', color: '#6B7280', marginTop: '2px' }}>{acc.address.substring(0, 20)}...{acc.address.substring(acc.address.length - 6)}</div>
                  </div>
                  <span style={{ background: acc.role === 'Farmer' ? '#DCFCE7' : acc.role === 'Buyer' ? '#DBEAFE' : '#FEF3C7', color: acc.role === 'Farmer' ? '#16A34A' : acc.role === 'Buyer' ? '#2563EB' : '#D97706', borderRadius: '20px', padding: '3px 12px', fontSize: '12px', fontWeight: '600' }}>
                    {acc.role}
                  </span>
                </div>
              ))}
            </div>
          </div>
        )}

        {/* ── ACTIVITY LOG ── */}
        {page === 'activity' && (
          <div style={{ maxWidth: '600px' }}>
            <h1 style={{ margin: '0 0 4px', fontSize: '28px', fontWeight: 'bold', color: '#111827' }}>Activity Log</h1>
            <p style={{ margin: '0 0 24px', color: '#6B7280', fontSize: '14px' }}>Participants registered during this session.</p>

            <div style={{ background: 'white', borderRadius: '16px', padding: '24px', boxShadow: '0 2px 12px rgba(0,0,0,0.06)' }}>
              {registered.length === 0 ? (
                <div style={{ textAlign: 'center', padding: '40px 0' }}>
                  <div style={{ fontSize: '40px', marginBottom: '12px' }}>📋</div>
                  <p style={{ color: '#6B7280', margin: 0 }}>No registrations yet this session.</p>
                </div>
              ) : (
                registered.map((r, i) => (
                  <div key={i} style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', padding: '14px 16px', border: '1.5px solid #E5E7EB', borderRadius: '10px', marginBottom: '8px' }}>
                    <div>
                      <div style={{ fontWeight: '600', fontSize: '13px', color: '#1F3864' }}>Registered as {r.role}</div>
                      <div style={{ fontFamily: 'monospace', fontSize: '12px', color: '#6B7280', marginTop: '2px' }}>{r.address.substring(0, 20)}...{r.address.substring(r.address.length - 6)}</div>
                    </div>
                    <span style={{ background: r.role === 'Farmer' ? '#DCFCE7' : r.role === 'Buyer' ? '#DBEAFE' : '#FEF3C7', color: r.role === 'Farmer' ? '#16A34A' : r.role === 'Buyer' ? '#2563EB' : '#D97706', borderRadius: '20px', padding: '3px 12px', fontSize: '12px', fontWeight: '600' }}>
                      {r.role}
                    </span>
                  </div>
                ))
              )}
            </div>
          </div>
        )}
      </div>
    </div>
  );
}