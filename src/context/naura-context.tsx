import React, { createContext, useContext, useState } from 'react';

export type UserRole = 'warga' | 'mitra_antar' | 'penjual' | 'admin';
export type WargaBerandaMode = 'berjalan' | 'belum_ada' | 'ditutup';

export interface PatunganItem {
  id: string;
  name: string;
  seller: string;
  unit: string;
  normalPrice: number;
  groupPrice: number;
  collectedQty: number;
  targetQty: number;
  deadlineText: string;
  pickupPlace: string;
  pickupTime: string;
  category: string;
  emoji: string;
}

export interface ApprovalRequest {
  id: string;
  agent: 'Agen Belanja' | 'Agen Operasional' | 'Agen Penjual';
  title: string;
  summary: string;
  impactAmount?: string;
  status: 'pending' | 'approved' | 'rejected';
  timestamp: string;
}

interface NauraContextValue {
  isAuthenticated: boolean;
  setIsAuthenticated: (v: boolean) => void;
  role: UserRole;
  setRole: (role: UserRole) => void;
  berandaMode: WargaBerandaMode;
  setBerandaMode: (mode: WargaBerandaMode) => void;
  userName: string;
  rtLabel: string;
  patunganList: PatunganItem[];
  joinPatungan: (id: string, qty: number) => void;
  approvals: ApprovalRequest[];
  resolveApproval: (id: string, decision: 'approved' | 'rejected') => void;
}

const INITIAL_PATUNGAN: PatunganItem[] = [
  {
    id: 'beras-1',
    name: 'Beras',
    seller: 'Penggilingan Sri Rejeki',
    unit: 'kg',
    normalPrice: 15500,
    groupPrice: 13000,
    collectedQty: 15,
    targetQty: 25,
    deadlineText: 'Tutup Kamis 20.00',
    pickupPlace: 'Rumah Bu Sari',
    pickupTime: 'Sabtu, 09.00–12.00',
    category: 'Beras',
    emoji: '🌾',
  },
  {
    id: 'telur-1',
    name: 'Telur',
    seller: 'Peternakan Jaya Makmur',
    unit: 'kg',
    normalPrice: 31000,
    groupPrice: 27500,
    collectedQty: 4,
    targetQty: 15,
    deadlineText: 'Tutup Kamis 20.00',
    pickupPlace: 'Rumah Bu Sari',
    pickupTime: 'Sabtu, 09.00–12.00',
    category: 'Telur',
    emoji: '🥚',
  },
  {
    id: 'minyak-1',
    name: 'Minyak Goreng',
    seller: 'Toko Grosir Berkah',
    unit: 'L',
    normalPrice: 18500,
    groupPrice: 16000,
    collectedQty: 12,
    targetQty: 20,
    deadlineText: 'Tutup Jumat 18.00',
    pickupPlace: 'Posko RT 05',
    pickupTime: 'Sabtu, 09.00–12.00',
    category: 'Minyak',
    emoji: '🫙',
  },
  {
    id: 'gula-1',
    name: 'Gula Pasir',
    seller: 'Toko Grosir Berkah',
    unit: 'kg',
    normalPrice: 17500,
    groupPrice: 15500,
    collectedQty: 8,
    targetQty: 15,
    deadlineText: 'Tutup Jumat 18.00',
    pickupPlace: 'Posko RT 05',
    pickupTime: 'Sabtu, 09.00–12.00',
    category: 'Gula',
    emoji: '🧂',
  },
];

const INITIAL_APPROVALS: ApprovalRequest[] = [
  {
    id: 'apr-1',
    agent: 'Agen Belanja',
    title: 'Konfirmasi Ikut Patungan Beras 2 kg',
    summary: 'Agen Belanja menyiapkan pengajuan 2 kg Beras (Rp26.000) pada patungan RT 05.',
    impactAmount: 'Rp26.000',
    status: 'pending',
    timestamp: 'Baru saja',
  },
  {
    id: 'apr-2',
    agent: 'Agen Operasional',
    title: 'Tutup Patungan Beras RT 03 & Tugaskan Mitra',
    summary: 'Kuota 25/25 kg terpenuhi. Rekomendasi kurir: Pak Budi (Mitra Antar).',
    impactAmount: 'Rp325.000',
    status: 'pending',
    timestamp: '10 menit lalu',
  },
  {
    id: 'apr-3',
    agent: 'Agen Penjual',
    title: 'Penyesuaian Harga Grosir Telur',
    summary: 'Rekomendasi harga patungan Rp27.500/kg berdasarkan stok & permintaan RT 05.',
    impactAmount: 'Rp27.500/kg',
    status: 'pending',
    timestamp: '1 jam lalu',
  },
];

const NauraContext = createContext<NauraContextValue | null>(null);

export function NauraProvider({ children }: { children: React.ReactNode }) {
  const [isAuthenticated, setIsAuthenticated] = useState(false);
  const [role, setRole] = useState<UserRole>('warga');
  const [berandaMode, setBerandaMode] = useState<WargaBerandaMode>('berjalan');
  const [patunganList, setPatunganList] = useState<PatunganItem[]>(INITIAL_PATUNGAN);
  const [approvals, setApprovals] = useState<ApprovalRequest[]>(INITIAL_APPROVALS);

  const joinPatungan = (id: string, qty: number) => {
    setPatunganList((prev) =>
      prev.map((item) =>
        item.id === id
          ? { ...item, collectedQty: Math.min(item.targetQty, item.collectedQty + qty) }
          : item
      )
    );
  };

  const resolveApproval = (id: string, decision: 'approved' | 'rejected') => {
    setApprovals((prev) =>
      prev.map((item) => (item.id === id ? { ...item, status: decision } : item))
    );
  };

  return (
    <NauraContext.Provider
      value={{
        isAuthenticated,
        setIsAuthenticated,
        role,
        setRole,
        berandaMode,
        setBerandaMode,
        userName: 'Bu Rismay',
        rtLabel: 'RT 05 / RW 03 · Kel. Tegallega',
        patunganList,
        joinPatungan,
        approvals,
        resolveApproval,
      }}
    >
      {children}
    </NauraContext.Provider>
  );
}

export function useNaura() {
  const ctx = useContext(NauraContext);
  if (!ctx) {
    throw new Error('useNaura must be used within NauraProvider');
  }
  return ctx;
}
