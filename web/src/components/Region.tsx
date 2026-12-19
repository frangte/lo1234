import { Check, MapPin, X } from 'lucide-react'
import { useState } from 'react'
import { alo } from '../lib/alo'
import { REGIONS, fold, regionName } from '../lib/regions'
import { useAlo } from '../lib/useAlo'

/** Province controls shown before and while searching. */
export function RegionBar() {
  const s = useAlo()
  const [open, setOpen] = useState(false)
  const { region, same, hide } = s.prefs

  // First visit: confirm the IP guess (it is often wrong on 4G, so never apply it silently).
  if (!region && s.guess) {
    return (
      <div className="region-bar">
        <p className="region-q">Có vẻ bồ ở <b>{regionName(s.guess)}</b>, đúng hông?</p>
        <div className="region-row">
          <button className="btn solid" onClick={() => alo.setPrefs({ region: s.guess })}>Đúng rồi</button>
          <button className="btn" onClick={() => setOpen(true)}>Chọn tỉnh khác</button>
        </div>
        {open && <RegionSheet onClose={() => setOpen(false)} />}
      </div>
    )
  }

  return (
    <div className="region-bar">
      <div className="region-row">
        <button className="btn" onClick={() => setOpen(true)}>
          <MapPin size={16} /> {region ? regionName(region) : 'Chọn tỉnh'}
          {hide && region && <span className="mut" style={{ fontWeight: 400 }}>· đang ẩn</span>}
        </button>
        <label className={`switch ${region ? '' : 'off'}`}>
          <input type="checkbox" checked={same && !!region} disabled={!region} onChange={(e) => alo.setPrefs({ same: e.target.checked })} />
          <span>Ưu tiên cùng tỉnh</span>
        </label>
      </div>
      {open && <RegionSheet onClose={() => setOpen(false)} />}
    </div>
  )
}

function RegionSheet({ onClose }: { onClose: () => void }) {
  const s = useAlo()
  const [q, setQ] = useState('')
  const list = REGIONS.filter((r) => fold(r.name).includes(fold(q)))
  const pick = (region: string) => {
    alo.setPrefs({ region, same: region ? s.prefs.same : false })
    onClose()
  }
  return (
    <div className="scrim bottom" onClick={onClose}>
      <div className="sheet" role="dialog" aria-modal="true" aria-label="Chọn tỉnh" onClick={(e) => e.stopPropagation()}>
        <div className="grab" />
        <div className="sheet-head">
          <h3>Bồ ở đâu nè?</h3>
          <button className="icon-btn" aria-label="Đóng" onClick={onClose}><X size={20} /></button>
        </div>
        <input className="region-search" placeholder="Tìm tỉnh, vd: da nang" value={q} onChange={(e) => setQ(e.target.value)} />
        <label className="region-hide">
          <span>
            <b>Ẩn tỉnh của tui</b>
            <small>Vẫn ghép theo tỉnh, nhưng người lạ không thấy bồ ở đâu</small>
          </span>
          <input type="checkbox" checked={s.prefs.hide} onChange={(e) => alo.setPrefs({ hide: e.target.checked })} />
        </label>
        <div className="region-list">
          {list.map((r) => (
            <button key={r.code} onClick={() => pick(r.code)}>
              {r.name}
              {s.prefs.region === r.code && <Check size={18} />}
              {!s.prefs.region && s.guess === r.code && <span className="mut" style={{ fontSize: 13 }}>có vẻ là đây</span>}
            </button>
          ))}
          {list.length === 0 && <p className="mut" style={{ textAlign: 'center' }}>Hông thấy tỉnh nào</p>}
          {s.prefs.region && !q && (
            <button className="mut" onClick={() => pick('')}>Không chọn tỉnh</button>
          )}
        </div>
      </div>
    </div>
  )
}
