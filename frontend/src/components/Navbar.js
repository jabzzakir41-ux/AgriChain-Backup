export default function Navbar({ wallet, role, onLogout }) {
  const handleLogout = async () => {
    // Clear the app state
    onLogout();
    // Reload the page to fully reset MetaMask connection
    window.location.reload();
  };

  return (
    <nav style={{
      background:     '#1F3864',
      color:          'white',
      padding:        '14px 24px',
      display:        'flex',
      justifyContent: 'space-between',
      alignItems:     'center',
      boxShadow:      '0 2px 8px rgba(0,0,0,0.15)',
    }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
        <span style={{ fontSize: '22px' }}>🌾</span>
        <span style={{ fontWeight: 'bold', fontSize: '18px' }}>AgriChain</span>
        {role && (
          <span style={{
            background:   'rgba(255,255,255,0.15)',
            borderRadius: '12px',
            padding:      '3px 12px',
            fontSize:     '13px',
          }}>
            {role}
          </span>
        )}
      </div>
      <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
        {wallet && (
          <span style={{ fontSize: '13px', opacity: 0.8, fontFamily: 'monospace' }}>
            {wallet.substring(0, 10)}...{wallet.substring(wallet.length - 6)}
          </span>
        )}
        {onLogout && (
          <button onClick={handleLogout} style={{
            background:   'rgba(255,255,255,0.15)',
            border:       '1px solid rgba(255,255,255,0.3)',
            color:        'white',
            borderRadius: '8px',
            padding:      '6px 14px',
            cursor:       'pointer',
            fontSize:     '13px',
          }}>
            Logout
          </button>
        )}
      </div>
    </nav>
  );
}