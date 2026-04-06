import { useState, useEffect } from 'react';
import { useParams } from 'react-router-dom';
import { getBatch, getVerificationRecord } from '../services/blockchain';
import StatusBadge from '../components/StatusBadge';
import QRCode from 'react-qr-code';

export default function TrackingPage() {
  const { batchId }   = useParams();
  const [batch,       setBatch]   = useState(null);
  const [verify,      setVerify]  = useState(null);
  const [loading,     setLoading] = useState(true);
  const [error,       setError]   = useState('');

  useEffect(() => {
    const load = async () => {
      try {
        const [b, v] = await Promise.all([
          getBatch(batchId),
          getVerificationRecord(batchId).catch(() => null),
        ]);
        setBatch(b);
        setVerify(v);
      } catch (e) {
        setError('Could not load batch data. Make sure the Hardhat node is running.');
      }
      setLoading(false);
    };
    load();
  }, [batchId]);

  const formatTime = (ts) => {
    try {
      const n = parseInt(ts);
      if (!n) return 'Not yet';
      return new Date(n * 1000).toLocaleString();
    } catch { return 'Unknown'; }
  };

  const formatAddr = (addr) => {
    if (!addr || addr.length < 10) return addr;
    return addr.substring(0, 10) + '...' + addr.substring(addr.length - 6);
  };

  if (loading) return (
    <div style={{ minHeight: '100vh', display: 'flex', alignItems: 'center', justifyContent: 'center', background: '#F8FAFC' }}>
      <div style={{ textAlign: 'center' }}>
        <div style={{ width: '48px', height: '48px', border: '4px solid #E5E7EB', borderTop: '4px solid #1F3864', borderRadius: '50%', margin: '0 auto 16px', animation: 'spin 1s linear infinite' }} />
        <p style={{ color: '#6B7280', fontSize: '15px', margin: 0 }}>Loading from blockchain...</p>
        <style>{`@keyframes spin { to { transform: rotate(360deg); } }`}</style>
      </div>
    </div>
  );

  if (error) return (
    <div style={{ minHeight: '100vh', display: 'flex', alignItems: 'center', justifyContent: 'center', background: '#F8FAFC', padding: '20px' }}>
      <div style={{ background: 'white', borderRadius: '20px', padding: '40px', maxWidth: '400px', textAlign: 'center', boxShadow: '0 4px 24px rgba(0,0,0,0.08)' }}>
        <div style={{ width: '64px', height: '64px', background: '#FEE2E2', borderRadius: '50%', display: 'flex', alignItems: 'center', justifyContent: 'center', margin: '0 auto 16px', fontSize: '28px' }}>⚠️</div>
        <h3 style={{ margin: '0 0 8px', color: '#111827' }}>Could Not Load Batch</h3>
        <p style={{ color: '#6B7280', fontSize: '14px', margin: '0 0 24px' }}>{error}</p>
        <button onClick={() => window.close()} style={{ padding: '12px 28px', background: '#1F3864', color: 'white', border: 'none', borderRadius: '10px', cursor: 'pointer', fontWeight: 'bold', fontSize: '14px' }}>
          Close Tab
        </button>
      </div>
    </div>
  );

  const steps = [
    { label: 'Registered',        done: true,                        icon: '🌱', color: '#16A34A' },
    { label: 'Buyer Approved',     done: verify?.buyerApproved,       icon: '🛒', color: '#2563EB' },
    { label: 'Export Confirmed',   done: verify?.exporterConfirmed,   icon: '🚢', color: '#7B3F00' },
    { label: 'Payment Released',   done: verify?.isFullyVerified,     icon: '💰', color: '#D97706' },
  ];

  return (
    <div style={{ minHeight: '100vh', background: '#F8FAFC' }}>

      {/* Header bar */}
      <div style={{ background: '#1F3864', padding: '16px 24px', display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <div style={{ width: '32px', height: '32px', background: 'rgba(255,255,255,0.15)', borderRadius: '8px', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '16px' }}>🌾</div>
          <div>
            <div style={{ color: 'white', fontWeight: 'bold', fontSize: '15px' }}>AgriChain</div>
            <div style={{ color: 'rgba(255,255,255,0.6)', fontSize: '11px' }}>Batch Tracking</div>
          </div>
        </div>
        <button
          onClick={() => window.close()}
          style={{ padding: '8px 18px', background: 'rgba(255,255,255,0.15)', border: '1px solid rgba(255,255,255,0.3)', color: 'white', borderRadius: '8px', cursor: 'pointer', fontWeight: '600', fontSize: '13px' }}
        >
          ✕ Close
        </button>
      </div>

      <div style={{ maxWidth: '640px', margin: '0 auto', padding: '28px 20px' }}>

        {/* Page title */}
        <div style={{ marginBottom: '24px' }}>
          <h1 style={{ margin: '0 0 4px', fontSize: '24px', fontWeight: 'bold', color: '#111827' }}>📱 Track and Verify</h1>
          <p style={{ margin: 0, color: '#6B7280', fontSize: '14px' }}>Live batch status pulled directly from the blockchain</p>
        </div>

        {/* QR Code card */}
        <div style={{ background: 'white', borderRadius: '20px', padding: '28px', boxShadow: '0 2px 16px rgba(0,0,0,0.06)', marginBottom: '20px', textAlign: 'center' }}>
          <div style={{ display: 'inline-block', padding: '18px', background: '#F8FAFC', borderRadius: '16px', border: '2px solid #E5E7EB', marginBottom: '14px' }}>
            <QRCode value={batchId} size={180} fgColor="#1F3864" bgColor="#F8FAFC" />
          </div>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '8px', marginBottom: '6px' }}>
            <span style={{ fontFamily: 'monospace', fontSize: '13px', color: '#374151', fontWeight: '600', background: '#F3F4F6', padding: '4px 12px', borderRadius: '6px' }}>{batchId}</span>
            {batch && <StatusBadge status={batch.status} />}
          </div>
          <p style={{ color: '#9CA3AF', fontSize: '12px', margin: 0 }}>Scan this QR code to verify produce authenticity</p>
        </div>

        {/* Progress tracker */}
        <div style={{ background: 'white', borderRadius: '20px', padding: '24px', boxShadow: '0 2px 16px rgba(0,0,0,0.06)', marginBottom: '20px' }}>
          <h3 style={{ margin: '0 0 20px', color: '#1F3864', fontSize: '15px' }}>🔄 Supply Chain Progress</h3>
          <div style={{ display: 'flex', alignItems: 'flex-start', gap: '0' }}>
            {steps.map((step, i) => (
              <div key={i} style={{ flex: 1, textAlign: 'center', position: 'relative' }}>
                {/* Connector line */}
                {i < steps.length - 1 && (
                  <div style={{ position: 'absolute', top: '20px', left: '50%', width: '100%', height: '3px', background: steps[i + 1].done ? '#16A34A' : '#E5E7EB', zIndex: 0 }} />
                )}
                {/* Circle */}
                <div style={{ width: '40px', height: '40px', borderRadius: '50%', background: step.done ? step.color : '#F3F4F6', border: `3px solid ${step.done ? step.color : '#E5E7EB'}`, display: 'flex', alignItems: 'center', justifyContent: 'center', margin: '0 auto 8px', position: 'relative', zIndex: 1, fontSize: '18px' }}>
                  {step.done ? '✅' : step.icon}
                </div>
                <div style={{ fontSize: '11px', fontWeight: '600', color: step.done ? '#111827' : '#9CA3AF', lineHeight: '1.3' }}>{step.label}</div>
              </div>
            ))}
          </div>
        </div>

        {/* Batch details card */}
        {batch && (
          <div style={{ background: 'white', borderRadius: '20px', padding: '24px', boxShadow: '0 2px 16px rgba(0,0,0,0.06)', marginBottom: '20px' }}>
            <h3 style={{ margin: '0 0 16px', color: '#1F3864', fontSize: '15px' }}>📦 Batch Details</h3>
            <div style={{ display: 'grid', gap: '0' }}>
              {[
                ['Batch ID',   batch.batchId],
                ['Crop Type',  batch.cropType],
                ['Quantity',   batch.quantity + ' kg'],
                ['GPS',        batch.gpsCoordinates],
                ['Inputs',     batch.inputsUsed],
                ['Farmer',     batch.farmer],
                ['Registered', formatTime(batch.timestamp)],
              ].map(([k, v], i, arr) => (
                <div key={k} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', padding: '12px 0', borderBottom: i < arr.length - 1 ? '1px solid #F3F4F6' : 'none' }}>
                  <span style={{ color: '#6B7280', fontSize: '13px', fontWeight: '500', width: '100px', flexShrink: 0 }}>{k}</span>
                  <span style={{ color: '#111827', fontSize: '13px', fontWeight: '600', textAlign: 'right', wordBreak: 'break-all', maxWidth: '60%' }}>{v}</span>
                </div>
              ))}
            </div>
          </div>
        )}

        {/* Verification status card */}
        {verify && (
          <div style={{ background: 'white', borderRadius: '20px', padding: '24px', boxShadow: '0 2px 16px rgba(0,0,0,0.06)', marginBottom: '20px' }}>
            <h3 style={{ margin: '0 0 16px', color: '#1F3864', fontSize: '15px' }}>✅ Verification Status</h3>

            {/* Buyer approval */}
            <div style={{ display: 'flex', alignItems: 'flex-start', gap: '14px', padding: '14px', background: verify.buyerApproved ? '#F0FDF4' : '#F9FAFB', borderRadius: '12px', marginBottom: '10px', border: `1px solid ${verify.buyerApproved ? '#BBF7D0' : '#E5E7EB'}` }}>
              <div style={{ width: '36px', height: '36px', borderRadius: '50%', background: verify.buyerApproved ? '#DCFCE7' : '#F3F4F6', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '18px', flexShrink: 0 }}>
                {verify.buyerApproved ? '✅' : '⭕'}
              </div>
              <div style={{ flex: 1 }}>
                <div style={{ fontWeight: '600', fontSize: '14px', color: verify.buyerApproved ? '#16A34A' : '#6B7280' }}>Buyer Quality Approval</div>
                {verify.buyerApproved ? (
                  <>
                    <div style={{ fontSize: '12px', color: '#6B7280', fontFamily: 'monospace', marginTop: '2px' }}>{formatAddr(verify.buyer)}</div>
                    <div style={{ fontSize: '12px', color: '#9CA3AF', marginTop: '2px' }}>{formatTime(verify.buyerApprovalTime)}</div>
                  </>
                ) : (
                  <div style={{ fontSize: '12px', color: '#9CA3AF', marginTop: '2px' }}>Awaiting buyer approval</div>
                )}
              </div>
            </div>

            {/* Exporter confirmation */}
            <div style={{ display: 'flex', alignItems: 'flex-start', gap: '14px', padding: '14px', background: verify.exporterConfirmed ? '#F0FDF4' : '#F9FAFB', borderRadius: '12px', marginBottom: '14px', border: `1px solid ${verify.exporterConfirmed ? '#BBF7D0' : '#E5E7EB'}` }}>
              <div style={{ width: '36px', height: '36px', borderRadius: '50%', background: verify.exporterConfirmed ? '#DCFCE7' : '#F3F4F6', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '18px', flexShrink: 0 }}>
                {verify.exporterConfirmed ? '✅' : '⭕'}
              </div>
              <div style={{ flex: 1 }}>
                <div style={{ fontWeight: '600', fontSize: '14px', color: verify.exporterConfirmed ? '#16A34A' : '#6B7280' }}>Exporter Confirmation</div>
                {verify.exporterConfirmed ? (
                  <>
                    <div style={{ fontSize: '12px', color: '#6B7280', fontFamily: 'monospace', marginTop: '2px' }}>{formatAddr(verify.exporter)}</div>
                    <div style={{ fontSize: '12px', color: '#9CA3AF', marginTop: '2px' }}>{formatTime(verify.exporterConfirmTime)}</div>
                  </>
                ) : (
                  <div style={{ fontSize: '12px', color: '#9CA3AF', marginTop: '2px' }}>Awaiting exporter confirmation</div>
                )}
              </div>
            </div>

            {/* Final verdict */}
            <div style={{ display: 'flex', alignItems: 'center', gap: '12px', padding: '16px', background: verify.isFullyVerified ? '#F0FDF4' : '#FFF8E1', borderRadius: '12px', border: `1.5px solid ${verify.isFullyVerified ? '#16A34A' : '#F0A500'}` }}>
              <div style={{ width: '40px', height: '40px', borderRadius: '50%', background: verify.isFullyVerified ? '#16A34A' : '#F0A500', display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: '20px', flexShrink: 0 }}>
                {verify.isFullyVerified ? '✅' : '⏳'}
              </div>
              <div>
                <div style={{ fontWeight: 'bold', fontSize: '14px', color: verify.isFullyVerified ? '#16A34A' : '#7A5C00' }}>
                  {verify.isFullyVerified ? 'Fully Verified — Payment Released to Farmer' : 'Awaiting Full Verification'}
                </div>
                <div style={{ fontSize: '12px', color: verify.isFullyVerified ? '#16A34A' : '#92400E', marginTop: '2px' }}>
                  {verify.isFullyVerified ? 'Both buyer and exporter have confirmed this batch' : 'Waiting for both buyer and exporter to approve'}
                </div>
              </div>
            </div>
          </div>
        )}

        {/* Close button */}
        <button
          onClick={() => window.close()}
          style={{ width: '100%', padding: '14px', background: '#1F3864', color: 'white', border: 'none', borderRadius: '12px', cursor: 'pointer', fontWeight: 'bold', fontSize: '15px' }}
        >
          ✕ Close Tab
        </button>

      </div>
    </div>
  );
}