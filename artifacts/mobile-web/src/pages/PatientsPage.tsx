import { useState } from 'react';
import { Link } from 'react-router-dom';
import { usePatients } from '../hooks/usePatients';
import { colors } from '../lib/colors';

export function PatientsPage() {
  const { data: patients, isLoading, error, refetch } = usePatients();
  const [search, setSearch] = useState('');
  const [scope, setScope] = useState<'all' | 'organisation' | 'shared'>('all');
  const term = search.trim().toLocaleLowerCase();
  const visible = patients?.filter(patient =>
    (scope === 'all' || (scope === 'shared' ? patient.isShared : !patient.isShared)) &&
    `${patient.name} ${patient.mrn ?? ''}`.toLocaleLowerCase().includes(term));

  return (
    <main className="connect-page" style={{ minHeight: '100dvh', background: colors.background, color: colors.foreground }}>
      <header className="connect-header" style={{ padding: '18px 20px', borderBottom: `1px solid ${colors.border}` }}>
        <Link to="/alerts" style={{ color: colors.primary, display: 'inline-flex', alignItems: 'center', minHeight: 44 }}>← Alerts</Link>
        <h1 style={{ fontSize: 20, margin: '8px 0' }}>Patients</h1>
        <p style={{ color: colors.mutedForeground, fontSize: 13, margin: 0 }}>All patient records you have access to, including those without open alerts.</p>
      </header>
      <div style={{ padding: 20 }}>
        <fieldset style={{ border: 0, padding: 0, margin: '0 0 16px' }}>
          <legend className="field__label" style={{ marginBottom: 8 }}>Record scope</legend>
          <div role="group" aria-label="Filter patient records" style={{ display: 'flex', flexWrap: 'wrap', gap: 8 }}>
            {([['all', 'All records'], ['organisation', 'My organisation'], ['shared', 'Shared with my organisation']] as const).map(([value, label]) => (
              <button key={value} type="button" className={scope === value ? 'btn btn-primary' : 'btn btn-ghost'} aria-pressed={scope === value} onClick={() => setScope(value)}>{label}</button>
            ))}
          </div>
        </fieldset>
        <label htmlFor="patient-search" className="field__label">Search by name or MRN</label>
        <input id="patient-search" type="search" className="input" value={search} onChange={event => setSearch(event.target.value)}
          placeholder="Patient name or MRN" style={{ marginTop: 8, fontSize: 16 }} />
      </div>
      {isLoading && <p role="status" className="loading-state">Loading patients…</p>}
      {error && <div role="alert" className="error-state">Couldn’t load the patient directory.
        <button className="btn btn-ghost" onClick={() => void refetch()} style={{ marginTop: 12, maxWidth: 240 }}>Try again</button>
      </div>}
      {!error && patients && <p role="status" style={{ padding: '0 20px', color: colors.mutedForeground, fontSize: 13 }}>
        {visible?.length} of {patients.length} patients
      </p>}
      {!error && visible?.length === 0 && <p className="empty-state">{term ? 'No patients match your search.' : 'No patient records are available to this account.'}</p>}
      {!error && <div className="connect-alert-grid">{visible?.map(patient => (
        <Link key={patient.id} to={`/patient/${patient.id}`} className="list-row connect-alert-row" style={{ textDecoration: 'none', overflowWrap: 'anywhere' }}>
          <div style={{ minWidth: 0 }}>
            <div className="list-row__title">{patient.name}</div>
            <div className="list-row__meta">{patient.mrn || 'MRN not recorded'}{patient.isShared && ' · Shared record · Read-only'}</div>
          </div>
        </Link>
      ))}</div>}
    </main>
  );
}
