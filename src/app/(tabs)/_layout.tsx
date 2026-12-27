import { Ionicons } from '@expo/vector-icons';
import { Tabs } from 'expo-router';
import React from 'react';
import { View } from 'react-native';

import { NauraColors } from '@/constants/naura-theme';
import { UserRole, useNaura } from '@/context/naura-context';

const TAB_CONFIG: Record<
  UserRole,
  {
    indexTitle: string;
    ordersTitle: string;
    ordersIcon: keyof typeof Ionicons.glyphMap;
    walletTitle: string;
    walletIcon: keyof typeof Ionicons.glyphMap;
    profileTitle: string;
  }
> = {
  warga: {
    indexTitle: 'Beranda',
    ordersTitle: 'Pesanan',
    ordersIcon: 'receipt-outline',
    walletTitle: 'Dompet',
    walletIcon: 'wallet-outline',
    profileTitle: 'Profil',
  },
  mitra_antar: {
    indexTitle: 'Beranda',
    ordersTitle: 'Tugas',
    ordersIcon: 'cube-outline',
    walletTitle: 'Pendapatan',
    walletIcon: 'cash-outline',
    profileTitle: 'Profil',
  },
  penjual: {
    indexTitle: 'Beranda',
    ordersTitle: 'Barang',
    ordersIcon: 'basket-outline',
    walletTitle: 'Pengiriman',
    walletIcon: 'bicycle-outline',
    profileTitle: 'Akun',
  },
  admin: {
    indexTitle: 'Beranda',
    ordersTitle: 'Persetujuan',
    ordersIcon: 'shield-checkmark-outline',
    walletTitle: 'Warga & RT',
    walletIcon: 'people-outline',
    profileTitle: 'Akun',
  },
};

function TabIconWithIndicator({
  name,
  color,
  size,
  focused,
}: {
  name: keyof typeof Ionicons.glyphMap;
  color: string;
  size: number;
  focused: boolean;
}) {
  return (
    <View style={{ alignItems: 'center', justifyContent: 'center', width: 48 }}>
      {focused && (
        <View
          style={{
            position: 'absolute',
            top: -10,
            width: 34,
            height: 2.5,
            borderRadius: 2,
            backgroundColor: NauraColors.primary,
          }}
        />
      )}
      <Ionicons name={name} size={size} color={color} />
    </View>
  );
}

export default function TabsLayout() {
  const { role } = useNaura();
  const cfg = TAB_CONFIG[role];

  return (
    <Tabs
      screenOptions={{
        headerShown: false,
        tabBarActiveTintColor: NauraColors.primary,
        tabBarInactiveTintColor: NauraColors.textSecondary,
        tabBarStyle: {
          backgroundColor: NauraColors.surface,
          borderTopColor: NauraColors.border,
          height: 66,
          paddingBottom: 8,
          paddingTop: 8,
        },
        tabBarLabelStyle: {
          fontSize: 11,
          fontWeight: '600',
        },
      }}
    >
      <Tabs.Screen
        name="index"
        options={{
          title: cfg.indexTitle,
          tabBarIcon: ({ color, size, focused }) => (
            <TabIconWithIndicator
              name="home-outline"
              size={size}
              color={color as string}
              focused={focused}
            />
          ),
        }}
      />
      <Tabs.Screen
        name="orders"
        options={{
          title: cfg.ordersTitle,
          tabBarIcon: ({ color, size, focused }) => (
            <TabIconWithIndicator
              name={cfg.ordersIcon}
              size={size}
              color={color as string}
              focused={focused}
            />
          ),
        }}
      />
      <Tabs.Screen
        name="wallet"
        options={{
          title: cfg.walletTitle,
          tabBarIcon: ({ color, size, focused }) => (
            <TabIconWithIndicator
              name={cfg.walletIcon}
              size={size}
              color={color as string}
              focused={focused}
            />
          ),
        }}
      />
      <Tabs.Screen
        name="profile"
        options={{
          title: cfg.profileTitle,
          tabBarIcon: ({ color, size, focused }) => (
            <TabIconWithIndicator
              name="person-outline"
              size={size}
              color={color as string}
              focused={focused}
            />
          ),
        }}
      />
    </Tabs>
  );
}
