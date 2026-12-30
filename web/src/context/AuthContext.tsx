import {
  createContext,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from "react";
import { api, AUTH_STORAGE_KEY } from "../services/api";
import type { AuthSession, RegisterResponse, UserRole } from "../types";

interface AuthContextValue {
  session: AuthSession | null;
  checking: boolean;
  login: (payload: {
    phone: string;
    password: string;
    role: UserRole;
    special_admin_id?: string;
  }) => Promise<AuthSession>;
  register: (payload: {
    first_name: string;
    last_name: string;
    phone: string;
    password: string;
    email?: string;
    role: "CLIENT" | "COURIER";
  }) => Promise<RegisterResponse>;
  logout: () => void;
}

const AuthContext = createContext<AuthContextValue | undefined>(undefined);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [session, setSession] = useState<AuthSession | null>(() => {
    try {
      const saved = localStorage.getItem(AUTH_STORAGE_KEY);
      return saved ? (JSON.parse(saved) as AuthSession) : null;
    } catch {
      return null;
    }
  });
  const [checking, setChecking] = useState(Boolean(session));

  useEffect(() => {
    if (!session) {
      setChecking(false);
      return;
    }
    api
      .getMe()
      .then((freshUser) => {
        const updated = { access_token: session.access_token, user: freshUser };
        setSession(updated);
        localStorage.setItem(AUTH_STORAGE_KEY, JSON.stringify(updated));
      })
      .catch(() => {
        localStorage.removeItem(AUTH_STORAGE_KEY);
        setSession(null);
      })
      .finally(() => setChecking(false));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const login: AuthContextValue["login"] = async (payload) => {
    const auth = await api.login(payload);
    setSession(auth);
    return auth;
  };

  const register: AuthContextValue["register"] = async (payload) => {
    const res = await api.register(payload);
    if ("access_token" in res && res.access_token) {
      setSession(res);
    }
    return res;
  };

  const logout = () => {
    localStorage.removeItem(AUTH_STORAGE_KEY);
    setSession(null);
  };

  return (
    <AuthContext.Provider value={{ session, checking, login, register, logout }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error("useAuth doit être utilisé dans AuthProvider");
  return ctx;
}
