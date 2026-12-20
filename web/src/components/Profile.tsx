import { Dices } from 'lucide-react'
import { alo } from '../lib/alo'
import { genderName } from '../../../shared/names'
import { ACTIVE_REGIONS, isActiveRegion, regionName } from '../lib/regions'
import { useAlo } from '../lib/useAlo'

const GENDERS = [
  { v: 'nam', label: 'Nam' },
  { v: 'nu', label: 'Nữ' },
  { v: '', label: 'Bí mật' },
] as const

/** Who I am to strangers: random name, gender, optional place. Saved on this device only. */
export function ProfileCard() {
  const s = useAlo()
  const { name, gender } = s.profile
  const region = isActiveRegion(s.prefs.region) ? s.prefs.region : ''
  const guess = !region && isActiveRegion(s.guess) ? s.guess : ''
  const pickRegion = (r: string) => alo.setPrefs({ region: r, same: r ? s.prefs.same : false })

  return (
    <section className="profile" aria-label="Hồ sơ của bồ">
      <div className="profile-name">
        <span className="mut">Người lạ sẽ thấy bồ là</span>
        <div className="profile-name-row">
          {s.profile.avatar && <span className="av xs av-pic"><img src={`/mascot/${s.profile.avatar}.svg`} alt="" className="av-img" /></span>}
          <b>{name || '…'}</b>
          <button className="icon-btn" aria-label="Đổi tên và avatar khác" title="Đổi tên và avatar khác" onClick={() => alo.rerollName()}>
            <Dices size={20} />
          </button>
        </div>
      </div>

      <div className="seg" role="radiogroup" aria-label="Giới tính">
        {GENDERS.map((g) => (
          <button key={g.label} role="radio" aria-checked={gender === g.v} className={gender === g.v ? 'on' : ''} onClick={() => alo.setProfile({ gender: g.v })}>
            {g.label}
          </button>
        ))}
      </div>

      <div className="seg" role="radiogroup" aria-label="Bồ ở đâu (không bắt buộc)">
        <button role="radio" aria-checked={!region} className={!region ? 'on' : ''} onClick={() => pickRegion('')}>Không nói</button>
        {ACTIVE_REGIONS.map((r) => (
          <button key={r} role="radio" aria-checked={region === r} className={region === r ? 'on' : ''} onClick={() => pickRegion(r)}>
            {regionName(r)}
          </button>
        ))}
      </div>
      {guess && (
        <p className="profile-hint">
          Có vẻ bồ ở <b>{regionName(guess)}</b>.{' '}
          <button className="link" onClick={() => pickRegion(guess)}>Đúng rồi</button>
        </p>
      )}
      {region && (
        <div className="profile-opts">
          <label className="switch">
            <input type="checkbox" checked={s.prefs.same} onChange={(e) => alo.setPrefs({ same: e.target.checked })} />
            <span>Ưu tiên người {regionName(region)}</span>
          </label>
          <label className="switch">
            <input type="checkbox" checked={s.prefs.hide} onChange={(e) => alo.setPrefs({ hide: e.target.checked })} />
            <span>Ẩn nơi ở</span>
          </label>
        </div>
      )}
    </section>
  )
}

/** One line: "anh Minh Dưa Lưới · Nam · TP.HCM". */
export function profileLine(name: string, gender: '' | 'nam' | 'nu', region: string) {
  return [name, genderName(gender), isActiveRegion(region) || region ? regionName(region) : ''].filter(Boolean).join(' · ')
}
