import { useState, useEffect } from 'react';
import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import LoginPage    from './pages/LoginPage';
import FarmerPage   from './pages/FarmerPage';
import BuyerPage    from './pages/BuyerPage';
import ExporterPage from './pages/ExporterPage';
import TrackingPage from './pages/TrackingPage';
import AdminPage    from './pages/AdminPage';
import Navbar       from './components/Navbar';
import { onAccountChange } from './services/metamask';
import { checkUserRole }   from './services/blockchain';

export default function App() {
  const [wallet, setWallet] = useState('');
  const [role,   setRole]   = useState('');

  useEffect(() => {
    onAccountChange(async (account) => {
      if (account) {
        const newRole = await checkUserRole(account);
        if (newRole) {
          setWallet(account);
          setRole(newRole);
        } else {
          setWallet('');
          setRole('');
        }
      } else {
        setWallet('');
        setRole('');
      }
    });
  }, []);

  const handleLogin  = (w, r) => { setWallet(w); setRole(r); };
  const handleLogout = () => { setWallet(''); setRole(''); window.location.reload(); };

  // Not logged in
  if (!wallet) return <LoginPage onLogin={handleLogin} />;

  // Farmer, Buyer, Exporter and Admin all have their own sidebar
  // so the Navbar is never shown
  const hasSidebar = role === 'Farmer' || role === 'Buyer' || role === 'Exporter' || role === 'Admin';

  return (
    <BrowserRouter>
      {!hasSidebar && <Navbar wallet={wallet} role={role} onLogout={handleLogout} />}
      <Routes>
        <Route path="/" element={
          role === 'Farmer'   ? <FarmerPage   wallet={wallet} onLogout={handleLogout} /> :
          role === 'Buyer'    ? <BuyerPage    wallet={wallet} onLogout={handleLogout} /> :
          role === 'Exporter' ? <ExporterPage wallet={wallet} onLogout={handleLogout} /> :
          role === 'Admin'    ? <AdminPage    wallet={wallet} onLogout={handleLogout} /> :
          <Navigate to="/" />
        } />
        <Route path="/tracking/:batchId" element={<TrackingPage />} />
        <Route path="/payment/:batchId"  element={<TrackingPage />} />
      </Routes>
    </BrowserRouter>
  );
}