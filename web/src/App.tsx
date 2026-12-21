import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import { CallBanner } from './components/Again'
import Layout from './components/Layout'
import Admin from './pages/Admin'
import { JoinRoom } from './components/PrivateRoom'
import Chat from './pages/Chat'
import Landing from './pages/Landing'
import { Privacy, Terms } from './pages/Legal'

export default function App() {
  return (
    <BrowserRouter>
      <CallBanner />
      <Routes>
        <Route path="/" element={<Landing />} />
        <Route element={<Layout />}>
          <Route path="/chat" element={<Chat />} />
          <Route path="/r/:code" element={<JoinRoom />} />
          <Route path="/dieu-khoan" element={<Terms />} />
          <Route path="/rieng-tu" element={<Privacy />} />
        </Route>
        <Route path="/admin" element={<Admin />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </BrowserRouter>
  )
}
