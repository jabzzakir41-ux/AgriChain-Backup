const colors = {
    Pending:  { bg: '#FFF3CD', color: '#856404', border: '#F59E0B' },
    Verified: { bg: '#D1ECF1', color: '#0C5460', border: '#2563EB' },
    Paid:     { bg: '#D4EDDA', color: '#155724', border: '#16A34A' },
    Disputed: { bg: '#F8D7DA', color: '#721C24', border: '#DC2626' },
    Unknown:  { bg: '#E2E3E5', color: '#383D41', border: '#6B7280' },
  };
  
  export default function StatusBadge({ status }) {
    const c = colors[status] || colors.Unknown;
    return (
      <span style={{
        background:   c.bg,
        color:        c.color,
        border:       `1.5px solid ${c.border}`,
        borderRadius: '20px',
        padding:      '4px 14px',
        fontWeight:   '600',
        fontSize:     '13px',
        display:      'inline-block',
      }}>
        {status}
      </span>
    );
  }