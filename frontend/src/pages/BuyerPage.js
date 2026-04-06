import { useState, useEffect } from 'react';
import QRCode from 'react-qr-code';
import {
  getBatch, requestVerification, approveQuality,
  depositPayment, rejectBatch,
  getVerificationRecord, getEscrowDetails,
  getBuyerBatches, getProduceRegistryContract,
} from '../services/blockchain';
import StatusBadge from '../components/StatusBadge';

export default function BuyerPage({ wallet, onLogout }) {
  const [page,      setPage]      = useState('overview');
  const [batchId,   setBatchId]   = useState('');
  const [batch,     setBatch]     = useState(null);
  const [batches,   setBatches]   = useState([]);
  const [amount,    setAmount]    = useState('');
  const [reason,    setReason]    = useState('');
  const [message,   setMessage]   = useState('');
  const [isError,   setIsError]   = useState(false);
  const [loading,   setLoading]   = useState(false);
  const [loadingBatches, setLoadingBatches] = useState(true);
  const [showModal, setShowModal] = useState(false);
  const [verifyData, setVerifyData] = useState(null);

  const [verificationState, setVerificationState] = useState('idle');
  const [approvalState,     setApprovalState]     = useState('idle');
  const [depositState,      setDepositState]      = useState('idle');
  const [rejectState,       setRejectState]       = useState('idle');

  // QR code URL — scanning opens the tracking page directly
  const trackingUrl = batch ? `${window.location.origin}/tracking/${batch.batchId}` : '';

  useEffect(() => {
    const loadBatches = async () => {
      setLoadingBatches(true);
      try {
        const ids = await getBuyerBatches(wallet);
        const loaded = await Promise.all(ids.map(id => getBatch(id).catch(() => null)));
        setBatches(loaded.filter(Boolean));
      } catch (e) {
        console.error('Error loading buyer batches:', e);
      }
      setLoadingBatches(false);
    };
    loadBatches();

    // Listen for new ProduceRegistered events in real time
    let contractRef = null;
    const listen = async () => {
      try {
        const contract = getProduceRegistryContract();
        contractRef = contract;
        contract.on('ProduceRegistered', async (batchId) => {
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
  const approvedBatches = batches.filter(b => b.status === 'Verified' || b.status === 'Paid').length;

  const handleSearch = async () => {
    if (!batchId) return;
    setLoading(true); setBatch(null); setMessage(''); setIsError(false); setVerifyData(null);
    setVerificationState('idle'); setApprovalState('idle'); setDepositState('idle'); setRejectState('idle');
    try {
      const result = await getBatch(batchId);
      setBatch(result);
      if (result.status === 'Disputed') setRejectState('done');
      try {
        const verify = await getVerificationRecord(batchId);
        setVerifyData(verify);
        if (verify.buyerApproved) { setApprovalState('done'); setVerificationState('done'); }
        if (verify.isFullyVerified) setVerificationState('done');
      } catch (e) {}
      try {
        const escrow = await getEscrowDetails(batchId);
        if (escrow.hasDeposit) setDepositState('done');
      } catch (e) {}
      setBatches(prev => prev.find(b => b.batchId === result.batchId) ? prev.map(b => b.batchId === result.batchId ? result : b) : [...prev, result]);
    } catch (e) {
      setMessage('Batch not found. Please check the Batch ID and try again.');
      setIsError(true);
    }
    setLoading(false);
  };

  const runAction = async (actionFn, args, setState, successMsg) => {
    setState('loading'); setMessage(''); setIsError(false);
    try {
      await actionFn(...args);
      setState('done');
      setMessage('✅ ' + successMsg);
    } catch (e) {
      setState('error');
      setMessage('Error: ' + (e.reason || e.message));
      setIsError(true);
    }
  };

  const formatTime = (ts) => {
    try { const n = parseInt(ts); if (!n) return 'Not yet'; return new Date(n * 1000).toLocaleString(); } catch { return 'Unknown'; }
  };
  const formatAddr = (addr) => {
    if (!addr || addr.length < 10) return addr;
    return addr.substring(0, 10) + '...' + addr.substring(addr.length - 6);
  };

  const sidebarItem = (id, icon, label) => (
    <div
      onClick={() => { setPage(id); setMessage(''); setBatch(null); }}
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

  const actionBtn = (state, idleLabel, doneLabel, onIdle, onRetry, color) => {
    const isLoading = state === 'loading';
    const isDone    = state === 'done';
    const isErr     = state === 'error';
    return (
      <button
        onClick={isDone ? null : isErr ? onRetry : onIdle}
        disabled={isLoading || isDone}
        style={{ flex: 1, padding: '12px', background: isLoading ? '#9CA3AF' : isDone ? '#16A34A' : isErr ? '#DC2626' : color, color: 'white', border: 'none', borderRadius: '10px', cursor: isLoading || isDone ? 'not-allowed' : 'pointer', fontWeight: 'bold', fontSize: '14px' }}
      >
        {isLoading ? '⏳ Signing...' : isDone ? '✅ ' + doneLabel : isErr ? '⚠️ Retry' : idleLabel}
      </button>
    );
  };

  const inputStyle = { flex: 1, padding: '11px 14px', border: '1.5px solid #E5E7EB', borderRadius: '10px', fontSize: '14px', outline: 'none' };

  const BatchCard = ({ b, showActions = false }) => (
    <div style={{ background: 'white', borderRadius: '16px', padding: '24px', boxShadow: '0 2px 12px rgba(0,0,0,0.06)', marginBottom: '16px' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
        <strong style={{ color: '#111827', fontSize: '16px' }}>Batch Details</strong>
        <StatusBadge status={b.status} />
      </div>
      {[['Batch ID', b.batchId], ['Farmer', b.farmer || '—'], ['Crop', b.cropType], ['Quantity', b.quantity + ' kg'], ['Origin', b.gpsCoordinates || '—']].map(([k, v]) => (
        <div key={k} style={{ display: 'flex', justifyContent: 'space-between', marginBottom: '8px', fontSize: '14px', borderBottom: '1px solid #F9FAFB', paddingBottom: '8px' }}>
          <span style={{ color: '#6B7280' }}>{k}</span>
          <span style={{ color: '#111827', fontWeight: '500', textAlign: 'right', maxWidth: '60%', wordBreak: 'break-all' }}>{v}</span>
        </div>
      ))}
      {(approvalState === 'done' || b.status === 'Verified' || b.status === 'Paid') && (
        <div style={{ background: '#DCFCE7', border: '1px solid #16A34A', borderRadius: '8px', padding: '10px 14px', display: 'flex', alignItems: 'center', gap: '8px', color: '#16A34A', fontSize: '13px', fontWeight: '500', marginTop: '8px' }}>
          ✅ Quality has been approved for this batch.
        </div>
      )}
      {showActions && (
        <div style={{ marginTop: '16px' }}>
          <div style={{ background: '#FFF8E1', border: '1px solid #F0A500', borderRadius: '8px', padding: '10px', marginBottom: '12px', fontSize: '12px', color: '#7A5C00' }}>
            🦊 MetaMask will sign each transaction
          </div>
          {message && (
            <div style={{ background: isError ? '#FEE2E2' : '#DCFCE7', border: `1px solid ${isError ? '#DC2626' : '#16A34A'}`, borderRadius: '8px', padding: '10px', color: isError ? '#DC2626' : '#16A34A', fontSize: '13px', marginBottom: '12px' }}>
              {message}
            </div>
          )}
          <div style={{ display: 'flex', gap: '8px', marginBottom: '8px' }}>
            {actionBtn(verificationState, '✅ Request Verification', 'Verification Requested',
              () => runAction(requestVerification, [b.batchId], setVerificationState, 'Verification requested'),
              () => { setVerificationState('idle'); setMessage(''); }, '#2563EB')}
            {actionBtn(approvalState, '✔ Approve', 'Approved',
              () => runAction(approveQuality, [b.batchId], setApprovalState, 'Quality approved'),
              () => { setApprovalState('idle'); setMessage(''); }, '#16A34A')}
          </div>
          <div style={{ display: 'flex', gap: '8px', marginBottom: '8px' }}>
            <input
              style={{ ...inputStyle, flex: 1 }}
              placeholder={depositState === 'done' ? 'Payment already deposited' : 'Amount in ETH'}
              type="number" value={amount}
              onChange={e => setAmount(e.target.value)}
              disabled={depositState === 'done'}
            />
            <button
              onClick={depositState === 'error'
                ? () => { setDepositState('idle'); setMessage(''); }
                : () => runAction(depositPayment, [b.batchId, parseFloat(amount)], setDepositState, 'Payment deposited')}
              disabled={depositState === 'loading' || depositState === 'done' || (!amount && depositState !== 'error')}
              style={{ padding: '11px 20px', background: depositState === 'loading' ? '#9CA3AF' : depositState === 'done' ? '#16A34A' : depositState === 'error' ? '#DC2626' : '#1F6B3E', color: 'white', border: 'none', borderRadius: '10px', cursor: 'pointer', fontWeight: 'bold', whiteSpace: 'nowrap' }}
            >
              {depositState === 'loading' ? '⏳' : depositState === 'done' ? '✅ Deposited' : depositState === 'error' ? '⚠️ Retry' : 'Deposit'}
            </button>
          </div>
          <input
            style={{ ...inputStyle, width: '100%', boxSizing: 'border-box', marginBottom: '8px', display: 'block' }}
            placeholder="Rejection reason (required to reject)"
            value={reason} onChange={e => setReason(e.target.value)}
            disabled={rejectState === 'done'}
          />
          <div style={{ display: 'flex', gap: '8px', marginBottom: '8px' }}>
            {actionBtn(rejectState, '✖ Reject', 'Rejected',
              () => reason ? runAction(rejectBatch, [b.batchId, reason], setRejectState, 'Batch rejected') : null,
              () => { setRejectState('idle'); setMessage(''); }, '#DC2626')}
            <button onClick={() => setShowModal(true)} style={{ flex: 1, padding: '12px', background: 'white', color: '#1F3864', border: '1.5px solid #1F3864', borderRadius: '10px', cursor: 'pointer', fontWeight: '600', fontSize: '14px' }}>
              📱 Track & QR
            </button>
          </div>
        </div>
      )}
    </div>
  );

  return (
    <div style={{ display: 'flex', minHeight: '100vh', background: '#F8FAFC' }}>
      {/* Sidebar */}
      <div style={{ width: '240px', background: 'white', borderRight: '1px solid #E5E7EB', padding: '24px 16px', display: 'flex', flexDirection: 'column', flexShrink: 0 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '8px', padding: '0 8px' }}>
          <div style={{ width: '36px', height: '36px', background: '#1F3864', borderRadius: '10px', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '20px' }}>🌾</div>
          <div>
            <div style={{ fontWeight: 'bold', fontSize: '15px', color: '#1F3864' }}>AgriChain</div>
            <div style={{ fontSize: '11px', color: '#9CA3AF' }}>Buyer Portal</div>
          </div>
        </div>
        <div style={{ fontSize: '11px', fontWeight: '600', color: '#9CA3AF', padding: '16px 8px 8px', letterSpacing: '0.05em' }}>MENU</div>
        {sidebarItem('overview', '📊', 'Overview')}
        {sidebarItem('pending',  '📋', 'Pending Batches')}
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
          <div style={{ fontSize: '11px', color: '#6B7280', marginTop: '2px' }}>Buyer Role · Hardhat</div>
        </div>
      </div>

      {/* Main content */}
      <div style={{ flex: 1, padding: '32px', overflowY: 'auto' }}>
        {page === 'overview' && (
          <div>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '24px' }}>
              <div>
                <h1 style={{ margin: 0, fontSize: '28px', fontWeight: 'bold', color: '#111827' }}>Buyer Dashboard</h1>
                <p style={{ margin: '4px 0 0', color: '#6B7280', fontSize: '14px' }}>Review produce quality and manage approval workflow</p>
              </div>
              <button onClick={() => setPage('pending')} style={{ padding: '10px 20px', background: '#1F3864', color: 'white', border: 'none', borderRadius: '10px', cursor: 'pointer', fontWeight: '600', fontSize: '14px' }}>
                📋 Review
              </button>
            </div>
            <div style={{ display: 'flex', gap: '16px', marginBottom: '32px', flexWrap: 'wrap' }}>
              {statCard(totalBatches,    'Total Batches',  'Available for review', 'white',   '#1F3864')}
              {statCard(pendingBatches,  'Pending Review', 'Awaiting approval',    '#D97706', 'white')}
              {statCard(approvedBatches, 'Approved',       'Quality confirmed',    '#16A34A', 'white')}
            </div>
            <h2 style={{ margin: '0 0 16px', fontSize: '18px', fontWeight: '600', color: '#111827' }}>Recent Activity</h2>
            {loadingBatches ? (
              <div style={{ background: 'white', borderRadius: '16px', padding: '40px', textAlign: 'center', boxShadow: '0 2px 12px rgba(0,0,0,0.06)' }}>
                <div style={{ fontSize: '24px', marginBottom: '8px' }}>⏳</div>
                <p style={{ color: '#6B7280', margin: 0 }}>Loading your batches from blockchain...</p>
              </div>
            ) : batches.length > 0 ? (
              <div style={{ background: 'white', borderRadius: '16px', boxShadow: '0 2px 12px rgba(0,0,0,0.06)', overflow: 'hidden' }}>
                {batches.slice(-5).reverse().map((b, i) => (
                  <div key={i} onClick={() => { setBatch(b); setBatchId(b.batchId); setPage('pending'); }} style={{ display: 'flex', alignItems: 'center', padding: '16px 20px', borderBottom: i < Math.min(batches.length, 5) - 1 ? '1px solid #F3F4F6' : 'none', cursor: 'pointer' }}>
                    <div style={{ width: '40px', height: '40px', background: '#F0FDF4', borderRadius: '10px', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '20px', marginRight: '14px' }}>🛒</div>
                    <div style={{ flex: 1 }}>
                      <div style={{ fontWeight: '600', fontSize: '14px', color: '#111827' }}>{b.cropType}</div>
                      <div style={{ fontSize: '12px', color: '#6B7280' }}>{b.quantity} kg · {b.gpsCoordinates}</div>
                      <div style={{ fontSize: '11px', color: '#9CA3AF' }}>{b.batchId}</div>
                    </div>
                    <StatusBadge status={b.status} />
                  </div>
                ))}
              </div>
            ) : (
              <div style={{ background: 'white', borderRadius: '16px', padding: '40px', textAlign: 'center', boxShadow: '0 2px 12px rgba(0,0,0,0.06)' }}>
                <div style={{ fontSize: '40px', marginBottom: '12px' }}>🛒</div>
                <p style={{ color: '#6B7280', margin: '0 0 16px' }}>No batches found. Search for a batch to review it.</p>
                <div style={{ display: 'flex', gap: '8px', maxWidth: '400px', margin: '0 auto' }}>
                  <input style={{ ...inputStyle, flex: 1 }} placeholder="Enter Batch ID" value={batchId} onChange={e => setBatchId(e.target.value)} onKeyDown={e => e.key === 'Enter' && handleSearch()} />
                  <button onClick={handleSearch} disabled={loading} style={{ padding: '11px 20px', background: '#1F3864', color: 'white', border: 'none', borderRadius: '10px', cursor: 'pointer', fontWeight: 'bold' }}>
                    {loading ? '...' : 'Search'}
                  </button>
                </div>
                {isError && message && <p style={{ color: '#DC2626', fontSize: '13px', marginTop: '8px' }}>{message}</p>}
              </div>
            )}
          </div>
        )}

        {page === 'pending' && (
          <div>
            <div style={{ marginBottom: '24px' }}>
              <h1 style={{ margin: 0, fontSize: '28px', fontWeight: 'bold', color: '#111827' }}>Pending Batches</h1>
              <p style={{ margin: '4px 0 0', color: '#6B7280', fontSize: '14px' }}>
                {loadingBatches ? 'Loading from blockchain...' : `${pendingBatches} awaiting your approval`}
              </p>
            </div>
            <div style={{ background: 'white', borderRadius: '16px', padding: '20px', boxShadow: '0 2px 12px rgba(0,0,0,0.06)', marginBottom: '20px' }}>
              <div style={{ display: 'flex', gap: '8px' }}>
                <input style={{ ...inputStyle, flex: 1 }} placeholder="Enter Batch ID to look up" value={batchId} onChange={e => setBatchId(e.target.value)} onKeyDown={e => e.key === 'Enter' && handleSearch()} />
                <button onClick={handleSearch} disabled={loading} style={{ padding: '11px 20px', background: '#1F3864', color: 'white', border: 'none', borderRadius: '10px', cursor: 'pointer', fontWeight: 'bold' }}>
                  {loading ? '...' : 'Search'}
                </button>
              </div>
              {isError && message && <p style={{ color: '#DC2626', fontSize: '13px', margin: '8px 0 0' }}>{message}</p>}
            </div>
            {loadingBatches ? (
              <div style={{ background: 'white', borderRadius: '16px', padding: '40px', textAlign: 'center', boxShadow: '0 2px 12px rgba(0,0,0,0.06)' }}>
                <div style={{ fontSize: '24px', marginBottom: '8px' }}>⏳</div>
                <p style={{ color: '#6B7280', margin: 0 }}>Loading your batches from blockchain...</p>
              </div>
            ) : batches.length === 0 && !batch ? (
              <div style={{ background: 'white', borderRadius: '16px', padding: '40px', textAlign: 'center', boxShadow: '0 2px 12px rgba(0,0,0,0.06)' }}>
                <div style={{ fontSize: '40px', marginBottom: '12px' }}>📋</div>
                <p style={{ color: '#6B7280', margin: 0 }}>Search for a batch above to start reviewing.</p>
              </div>
            ) : (
              <>
                {batch && <BatchCard b={batch} showActions={true} />}
                {batches.filter(b => b.batchId !== batch?.batchId).map((b, i) => (
                  <BatchCard key={i} b={b} showActions={false} />
                ))}
              </>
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

            {/* QR Code — encodes the tracking URL */}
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