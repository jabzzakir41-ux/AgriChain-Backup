import { useState, useEffect } from 'react';
import {
  isMetaMaskInstalled,
  switchToHardhatNetwork,
  formatAddress,
  onAccountChange,
} from '../services/metamask';
import { checkUserRole } from '../services/blockchain';

export default function LoginPage({ onLogin }) {
  const [status, setStatus] = useState('idle');
  const [error, setError] = useState('');
  const [metaMaskOk, setMetaMaskOk] = useState(false);

  useEffect(() => {
    setMetaMaskOk(isMetaMaskInstalled());
    onAccountChange(async (account) => {
      if (account) await handleAccountConnected(account);
    });
  }, []);

  const handleAccountConnected = async (account) => {
    setStatus('checking');
    setError('');
    try {
      const role = await checkUserRole(account);
      if (role) {
        onLogin(account, role);
      } else {
        setStatus('error');
        setError(
          'Wallet ' +
            formatAddress(account) +
            ' is not registered. Please ask the admin to register your wallet address.'
        );
      }
    } catch (e) {
      setStatus('error');
      setError('Failed to check role. Make sure the Hardhat node is running.');
    }
  };

  const handleConnect = async () => {
    if (!isMetaMaskInstalled()) {
      setError('MetaMask is not installed. Please install it from metamask.io');
      return;
    }
    setStatus('connecting');
    setError('');
    try {
      await switchToHardhatNetwork();

      // Force MetaMask to show account picker every time
      await window.ethereum.request({
        method: 'wallet_requestPermissions',
        params: [{ eth_accounts: {} }],
      });

      // Get the selected account
      const accounts = await window.ethereum.request({
        method: 'eth_accounts',
      });

      if (!accounts || accounts.length === 0) {
        setStatus('error');
        setError('No account selected. Please try again.');
        return;
      }

      await handleAccountConnected(accounts[0]);
    } catch (e) {
      setStatus('error');
      if (e.code === 4001) {
        setError('Connection rejected. Please approve the MetaMask connection request.');
      } else {
        setError(e.message || 'Failed to connect wallet');
      }
    }
  };

  const isLoading = status === 'connecting' || status === 'checking';

  const outerStyle = {
    minHeight: '100vh',
    background: 'linear-gradient(135deg, #1F3864 0%, #2E75B6 100%)',
    display: 'flex',
    alignItems: 'center',
    justifyContent: 'center',
    padding: '20px',
  };

  const cardStyle = {
    background: 'white',
    borderRadius: '24px',
    padding: '48px 40px',
    width: '100%',
    maxWidth: '420px',
    boxShadow: '0 20px 60px rgba(0,0,0,0.3)',
    textAlign: 'center',
  };

  const warningStyle = {
    background: '#FEF3C7',
    border: '1px solid #F59E0B',
    borderRadius: '10px',
    padding: '12px',
    marginBottom: '20px',
    fontSize: '13px',
    color: '#92400E',
  };

  const errorStyle = {
    background: '#FEE2E2',
    border: '1px solid #DC2626',
    borderRadius: '10px',
    padding: '12px',
    marginBottom: '20px',
    fontSize: '13px',
    color: '#DC2626',
    textAlign: 'left',
  };

  const btnStyle = {
    width: '100%',
    padding: '16px',
    background: isLoading ? '#9CA3AF' : '#F6851B',
    color: 'white',
    border: 'none',
    borderRadius: '14px',
    fontSize: '16px',
    fontWeight: 'bold',
    cursor: isLoading ? 'not-allowed' : 'pointer',
    display: 'flex',
    alignItems: 'center',
    justifyContent: 'center',
    gap: '10px',
  };

  const steps = [
    '1. Make sure MetaMask is installed',
    '2. Switch MetaMask to Hardhat Local network',
    '3. Click Connect — MetaMask will ask which account to use',
    '4. Select your account and click Connect',
  ];

  const roleIcons = [
    { icon: '🌱', label: 'Farmer' },
    { icon: '🛒', label: 'Buyer' },
    { icon: '🚢', label: 'Exporter' },
    { icon: '⚙️', label: 'Admin' },
  ];

  return (
    <div style={outerStyle}>
      <div style={cardStyle}>

        <div style={{ marginBottom: '32px' }}>
          <div style={{ fontSize: '56px', marginBottom: '12px' }}>🌾</div>
          <h1 style={{ margin: 0, fontSize: '28px', fontWeight: 'bold', color: '#1F3864' }}>
            AgriChain
          </h1>
          <p style={{ margin: '8px 0 0', color: '#6B7280', fontSize: '14px' }}>
            Transparent Agricultural Supply Chain
          </p>
        </div>

        <div style={{ background: '#F8FAFC', borderRadius: '12px', padding: '16px', marginBottom: '28px', textAlign: 'left' }}>
          <p style={{ margin: '0 0 8px', fontWeight: '600', fontSize: '13px', color: '#1F3864' }}>
            How to connect:
          </p>
          {steps.map((step) => (
            <p key={step} style={{ margin: '4px 0', fontSize: '12px', color: '#6B7280' }}>
              {step}
            </p>
          ))}
        </div>

        {!metaMaskOk && (
          <div style={warningStyle}>
            MetaMask not detected. Visit metamask.io to install it.
          </div>
        )}

        {error && (
          <div style={errorStyle}>
            {error}
          </div>
        )}

        <button onClick={handleConnect} disabled={isLoading} style={btnStyle}>
          <span style={{ fontSize: '20px' }}>🦊</span>
          {status === 'connecting'
            ? 'Opening MetaMask...'
            : status === 'checking'
            ? 'Checking your role...'
            : 'Connect with MetaMask'}
        </button>

        <div style={{ marginTop: '24px', display: 'flex', justifyContent: 'center', gap: '16px' }}>
          {roleIcons.map((r) => (
            <div key={r.label} style={{ textAlign: 'center' }}>
              <div style={{ fontSize: '20px' }}>{r.icon}</div>
              <div style={{ fontSize: '11px', color: '#9CA3AF', marginTop: '2px' }}>{r.label}</div>
            </div>
          ))}
        </div>

        <p style={{ marginTop: '20px', fontSize: '11px', color: '#9CA3AF', lineHeight: '1.5' }}>
          Your role is automatically detected from the blockchain.
          No password required.
        </p>

      </div>
    </div>
  );
}