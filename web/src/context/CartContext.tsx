import {
  createContext,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from "react";
import type { CartItem, Product } from "../types";

interface CartContextValue {
  items: CartItem[];
  totalItemsCount: number;
  subtotalFcfa: number;
  addItem: (product: Product, quantity: number) => void;
  updateQuantity: (productId: string, quantity: number) => void;
  removeItem: (productId: string) => void;
  clearCart: () => void;
}

const CART_STORAGE_KEY = "sama_sagnse_cart_v2";

const CartContext = createContext<CartContextValue | undefined>(undefined);

export function CartProvider({ children }: { children: ReactNode }) {
  const [items, setItems] = useState<CartItem[]>(() => {
    try {
      const saved = localStorage.getItem(CART_STORAGE_KEY);
      return saved ? (JSON.parse(saved) as CartItem[]) : [];
    } catch {
      return [];
    }
  });

  useEffect(() => {
    localStorage.setItem(CART_STORAGE_KEY, JSON.stringify(items));
  }, [items]);

  const addItem = (product: Product, quantity: number) => {
    setItems((prev) => {
      const existing = prev.find((i) => i.product.id === product.id);
      if (existing) {
        const nextQty = Math.min(
          product.stock_quantity,
          Number((existing.quantity + quantity).toFixed(2))
        );
        return prev.map((i) =>
          i.product.id === product.id ? { product, quantity: nextQty } : i
        );
      }
      const clamped = Math.max(
        product.min_order_qty,
        Math.min(product.stock_quantity, Number(quantity.toFixed(2)))
      );
      return [...prev, { product, quantity: clamped }];
    });
  };

  const updateQuantity = (productId: string, quantity: number) => {
    setItems((prev) =>
      prev.map((i) => {
        if (i.product.id !== productId) return i;
        const clamped = Math.max(
          i.product.min_order_qty,
          Math.min(i.product.stock_quantity, Number(quantity.toFixed(2)))
        );
        return { ...i, quantity: clamped };
      })
    );
  };

  const removeItem = (productId: string) => {
    setItems((prev) => prev.filter((i) => i.product.id !== productId));
  };

  const clearCart = () => setItems([]);

  const subtotalFcfa = useMemo(
    () =>
      items.reduce(
        (sum, item) => sum + Math.round(item.quantity * item.product.price_fcfa),
        0
      ),
    [items]
  );

  return (
    <CartContext.Provider
      value={{
        items,
        totalItemsCount: items.length,
        subtotalFcfa,
        addItem,
        updateQuantity,
        removeItem,
        clearCart,
      }}
    >
      {children}
    </CartContext.Provider>
  );
}

export function useCart(): CartContextValue {
  const ctx = useContext(CartContext);
  if (!ctx) throw new Error("useCart doit être utilisé dans CartProvider");
  return ctx;
}
