import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import React from 'react';
import {
  ScrollView,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import {
  NauraMintGradient,
  OutlineButton,
  cardShadow,
} from '@/components/naura-ui';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';
import { useNaura } from '@/context/naura-context';

export default function ProfileTabScreen() {
  const router = useRouter();
  const { userName, rtLabel, setIsAuthenticated, approvals } = useNaura();
  const pendingCount = approvals.filter((a) => a.status === 'pending').length;

  const menuItems = [
    {
      title: 'Data diri',
      sub: 'Nama dan nomor HP',
      onPress: () => {},
    },
    {
      title: 'Alamat rumah',
      sub: 'Jl. Melati No. 12, RT 05',
      onPress: () => {},
    },
    {
      title: 'Pesanan saya',
      sub: '1 selesai · 2 berjalan',
      onPress: () => router.push('/(tabs)/orders'),
    },
    {
      title: 'Persetujuan AI (Human Gate)',
      sub: `${pendingCount} menunggu keputusan`,
      onPress: () => router.push('/persetujuan'),
    },
    {
      title: 'Chat AI NAURA',
      sub: 'Agen Belanja, Operasional & Penjual',
      onPress: () => router.push('/chat-ai'),
    },
  ];

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <NauraMintGradient height={240} />
      <ScrollView contentContainerStyle={styles.scroll}>
        <Text style={styles.pageTitle}>Profil saya</Text>

        <View style={styles.profileHeader}>
          <View style={styles.avatar}>
            <Text style={styles.avatarText}>R</Text>
          </View>
          <Text style={styles.name}>{userName}</Text>
          <Text style={styles.rtText}>{rtLabel}</Text>
        </View>

        <View style={[styles.menuCard, cardShadow]}>
          {menuItems.map((item, idx) => (
            <TouchableOpacity
              key={item.title}
              style={[
                styles.menuItem,
                idx < menuItems.length - 1 && styles.menuBorder,
              ]}
              onPress={item.onPress}
            >
              <View>
                <Text style={styles.menuTitle}>{item.title}</Text>
                <Text style={styles.menuSub}>{item.sub}</Text>
              </View>
              <Ionicons
                name="chevron-forward"
                size={18}
                color={NauraColors.textMuted}
              />
            </TouchableOpacity>
          ))}
        </View>

        <OutlineButton
          title="Keluar"
          danger
          onPress={() => {
            setIsAuthenticated(false);
            router.replace('/login');
          }}
        />
      </ScrollView>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe: {
    flex: 1,
    backgroundColor: NauraColors.bgPage,
  },
  scroll: {
    paddingHorizontal: 20,
    paddingTop: 16,
    paddingBottom: 32,
    gap: 16,
  },
  pageTitle: {
    textAlign: 'center',
    fontSize: 16,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  profileHeader: {
    alignItems: 'center',
    gap: 6,
    marginVertical: 8,
  },
  avatar: {
    width: 72,
    height: 72,
    borderRadius: 36,
    backgroundColor: NauraColors.primary,
    alignItems: 'center',
    justifyContent: 'center',
  },
  avatarText: {
    fontSize: 28,
    fontWeight: '800',
    color: '#fff',
  },
  name: {
    fontSize: 20,
    fontWeight: '800',
    color: NauraColors.textPrimary,
    marginTop: 4,
  },
  rtText: {
    fontSize: 12,
    color: NauraColors.textSecondary,
  },
  menuCard: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.xl,
    overflow: 'hidden',
  },
  menuItem: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 16,
    paddingVertical: 14,
  },
  menuBorder: {
    borderBottomWidth: 1,
    borderBottomColor: NauraColors.border,
  },
  menuTitle: {
    fontSize: 14,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  menuSub: {
    fontSize: 12,
    color: NauraColors.textSecondary,
    marginTop: 2,
  },
});
