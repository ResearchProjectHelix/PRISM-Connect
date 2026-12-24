import { useState } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { colors } from '../lib/colors';

export function LoginPage() {
  const { signIn } = useAuth();
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const deactivated = searchParams.get('deactivated') === '1';

  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSignIn = async (event: React.FormEvent) => {
    event.preventDefault();
    if (!email.trim() || !password) {
      setError('Please enter your email and password.');
      return;
    }

    setError(null);
    setIsLoading(true);
    const result = await signIn(email.trim(), password);

    if (result.error) {
      setError('Unable to sign in. Check your credentials and connection, then try again.');
      setIsLoading(false);
      return;
    }

    navigate('/alerts', { replace: true });
  };

  return (
    <main
      style={{
        minHeight: '100dvh',
        width: '100%',
        boxSizing: 'border-box',
        overflowY: 'auto',
        backgroundColor: colors.background,
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
        padding: '28px 24px 24px',
      }}
    >
      <header style={{ width: '100%', maxWidth: 520, display: 'flex', flexDirection: 'column' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 16, marginBottom: 12 }}>
          <img
            src="/icons/icon-round.png"
            alt="PRISM"
            style={{
              width: 76,
              height: 76,
              flexShrink: 0,
              borderRadius: 18,
              objectFit: 'cover',
              border: `1px solid ${colors.border}`,
            }}
          />
          <div>
            <div style={{ color: colors.foreground, fontSize: 24, fontWeight: 700, letterSpacing: 2 }}>
              PRISM
            </div>
            <div style={{ color: colors.primary, fontSize: 11, fontWeight: 700, letterSpacing: 2 }}>
              CONNECT
            </div>
          </div>
        </div>

        <h1 style={{ color: colors.foreground, fontSize: 28, lineHeight: 1.2, margin: '18px 0 8px' }}>
          Welcome back
        </h1>
        <p style={{ color: colors.mutedForeground, fontSize: 14, lineHeight: 1.55, margin: 0 }}>
          Sign in with your PRISM account to view clinical alerts and patient records.
        </p>

        {deactivated && (
          <div style={alertStyle} role="alert">
            Your account has been deactivated. Please contact your organisation administrator.
          </div>
        )}
      </header>

      <form
        onSubmit={handleSignIn}
        style={{ width: '100%', maxWidth: 520, marginTop: 28, display: 'flex', flexDirection: 'column', gap: 16 }}
      >
        <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
          <label htmlFor="login-email" style={labelStyle}>Email</label>
          <input
            id="login-email"
            type="email"
            value={email}
            onChange={(event) => { setEmail(event.target.value); setError(null); }}
            placeholder="clinician@hospital.ie"
            autoComplete="username"
            autoCapitalize="none"
            autoCorrect="off"
            disabled={isLoading}
            style={inputStyle}
          />
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
          <label htmlFor="login-password" style={labelStyle}>Password</label>
          <div style={{ position: 'relative' }}>
            <input
              id="login-password"
              type={showPassword ? 'text' : 'password'}
              value={password}
              onChange={(event) => { setPassword(event.target.value); setError(null); }}
              placeholder="Enter your password"
              autoComplete="current-password"
              autoCapitalize="none"
              autoCorrect="off"
              disabled={isLoading}
              style={{ ...inputStyle, paddingRight: 64 }}
            />
            <button
              type="button"
              onClick={() => setShowPassword((visible) => !visible)}
              aria-label={showPassword ? 'Hide password' : 'Show password'}
              style={{
                position: 'absolute',
                right: 12,
                top: '50%',
                transform: 'translateY(-50%)',
                background: 'none',
                border: 'none',
                color: colors.mutedForeground,
                fontSize: 12,
                cursor: 'pointer',
              }}
            >
              {showPassword ? 'Hide' : 'Show'}
            </button>
          </div>
        </div>

        {error && <div style={alertStyle} role="alert">{error}</div>}

        <button
          type="submit"
          disabled={isLoading || !email.trim().includes('@') || !password}
          aria-busy={isLoading}
          style={{
            borderRadius: 10,
            minHeight: 52,
            border: 'none',
            backgroundColor: colors.primary,
            color: colors.primaryForeground,
            fontSize: 15,
            fontWeight: 700,
            letterSpacing: 0.3,
            cursor: isLoading ? 'default' : 'pointer',
            opacity: isLoading ? 0.7 : 1,
            marginTop: 4,
          }}
        >
          {isLoading ? 'Signing in…' : 'Sign In'}
        </button>
      </form>

      <p style={{ width: '100%', maxWidth: 520, color: colors.mutedForeground, fontSize: 12, lineHeight: 1.5, textAlign: 'center', marginTop: 26 }}>
        Account access is managed by your organisation administrator.
      </p>
    </main>
  );
}

const labelStyle: React.CSSProperties = {
  color: colors.mutedForeground,
  fontSize: 12,
  fontWeight: 700,
  letterSpacing: 1.1,
  textTransform: 'uppercase',
};

const inputStyle: React.CSSProperties = {
  width: '100%',
  height: 52,
  borderRadius: 12,
  border: `1px solid ${colors.border}`,
  backgroundColor: colors.input,
  color: colors.foreground,
  fontSize: 15,
  padding: '0 14px',
  boxSizing: 'border-box',
};

const alertStyle: React.CSSProperties = {
  marginTop: 16,
  padding: 14,
  borderRadius: 10,
  border: '1px solid #cf5a5a44',
  backgroundColor: '#cf5a5a18',
  color: colors.destructive,
  fontSize: 13,
  lineHeight: 1.5,
};
