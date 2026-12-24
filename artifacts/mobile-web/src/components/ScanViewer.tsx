import { useEffect, useRef, useState } from 'react';
import type { ScanWithUrl } from '../hooks/useDocuments';
import { colors } from '../lib/colors';

function isPdf(doc: ScanWithUrl): boolean {
  return (doc.file_name ?? '').toLowerCase().endsWith('.pdf');
}

function isImage(doc: ScanWithUrl): boolean {
  return /\.(png|jpe?g|gif|webp)$/i.test(doc.file_name ?? '');
}

export function ScanViewer({ doc, onClose, patientLabel }: { doc: ScanWithUrl; onClose: () => void; patientLabel?: string }) {
  const dialog = useRef<HTMLDialogElement>(null);
  const closeButton = useRef<HTMLButtonElement>(null);
  const [zoom, setZoom] = useState(1);
  useEffect(() => {
    const previousFocus = document.activeElement instanceof HTMLElement ? document.activeElement : null;
    const modal = dialog.current;
    if (modal && !modal.open) modal.showModal();
    closeButton.current?.focus();
    return () => { modal?.close(); previousFocus?.focus(); };
  }, [onClose]);
  useEffect(() => setZoom(1), [doc.id]);
  return (
    <dialog ref={dialog} className="scan-viewer-dialog" role="dialog" aria-label={patientLabel ? `${patientLabel} — ${doc.name}` : doc.name}
      onCancel={(event) => { event.preventDefault(); onClose(); }}
      style={{
        position: 'fixed',
        margin: 0, padding: 0, border: 0,
        width: '100vw', height: '100dvh', maxWidth: 'none', maxHeight: 'none',
        inset: 0,
        backgroundColor: '#000000cc',
        zIndex: 50,
        flexDirection: 'column',
      }}
      onClick={onClose}
    >
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
          padding: '14px 16px',
          backgroundColor: colors.surface,
        }}
        onClick={(e) => e.stopPropagation()}
      >
        <div style={{ minWidth: 0, overflowWrap: 'anywhere' }}>
          {patientLabel && <div style={{ color: colors.mutedForeground, fontSize: 12, marginBottom: 4 }}>{patientLabel}</div>}
          <div style={{ color: colors.foreground, fontWeight: 600, fontSize: 14 }}>
            {doc.name}
          </div>
          <div style={{ color: colors.mutedForeground, fontSize: 12 }}>
            {doc.type} {doc.doc_date ? `\u00b7 ${doc.doc_date}` : ''}
          </div>
        </div>
        <button
          ref={closeButton}
          onClick={onClose}
          style={{
            background: 'none',
            border: 'none',
            color: colors.mutedForeground,
            fontSize: 22,
            cursor: 'pointer',
            lineHeight: 1,
            minWidth: 44, minHeight: 44, flexShrink: 0,
          }}
          aria-label="Close"
        >
          &times;
        </button>
      </div>

      <div
        style={{ flex: 1, minHeight: 0, overflow: 'auto', display: 'flex', alignItems: 'center', justifyContent: 'center' }}
        onClick={(e) => e.stopPropagation()}
      >
        {!doc.fileUrl && (
          <span role={doc.fileState === 'loading' ? 'status' : doc.fileState === 'unavailable' ? 'alert' : undefined} style={{ color: colors.mutedForeground }}>
            {doc.fileState === 'loading'
              ? 'Loading file…'
              : doc.fileState === 'no_file'
              ? 'This record has no file attached. It does not provide a viewable scan.'
              : 'The file is currently unavailable. Close this viewer and try opening it again.'}
          </span>
        )}
        {doc.fileUrl && isPdf(doc) && (
          <iframe
            src={doc.fileUrl}
            title={doc.name}
            style={{ width: '100%', height: '100%', border: 'none' }}
          />
        )}
        {doc.fileUrl && isImage(doc) && (
          <div style={{ width: `${zoom * 100}%`, height: `${zoom * 100}%`, flex: 'none' }}>
            <img
              src={doc.fileUrl}
              alt={doc.name}
              style={{ width: '100%', height: '100%', maxWidth: 'none', maxHeight: 'none', objectFit: 'contain' }}
            />
          </div>
        )}
        {doc.fileUrl && !isPdf(doc) && !isImage(doc) && (
          <div style={{ textAlign: 'center', color: colors.mutedForeground, padding: 24 }}>
            <p>This file type can't be previewed inline.</p>
            <a href={doc.fileUrl} target="_blank" rel="noreferrer" style={{ color: colors.primary }}>
              Open in a new tab
            </a>
          </div>
        )}
      </div>

      {doc.fileUrl && isImage(doc) && (
        <div
          role="group"
          aria-label="Scan zoom controls"
          onClick={(e) => e.stopPropagation()}
          style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 12, padding: '10px 16px', backgroundColor: colors.surface }}
        >
          <button type="button" onClick={() => setZoom((value) => Math.max(1, value - 0.5))} disabled={zoom <= 1} aria-label="Zoom out" style={zoomButtonStyle}>−</button>
          <span aria-live="polite" style={{ minWidth: 48, textAlign: 'center', color: colors.mutedForeground, fontSize: 12 }}>{Math.round(zoom * 100)}%</span>
          <button type="button" onClick={() => setZoom((value) => Math.min(4, value + 0.5))} disabled={zoom >= 4} aria-label="Zoom in" style={zoomButtonStyle}>+</button>
          <button type="button" onClick={() => setZoom(1)} disabled={zoom === 1} style={{ ...zoomButtonStyle, width: 'auto', padding: '0 12px', fontSize: 12 }}>Fit</button>
        </div>
      )}
    </dialog>
  );
}

const zoomButtonStyle: React.CSSProperties = {
  minWidth: 40,
  minHeight: 40,
  border: `1px solid ${colors.border}`,
  borderRadius: 8,
  background: colors.surfaceHigh,
  color: colors.foreground,
  fontSize: 20,
};
