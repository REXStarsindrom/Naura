import React from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { NauraTopBar, PrimaryButton, formatRupiah } from '@/components/naura-ui';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';
import { useNaura } from '@/context/naura-context';

export default function WalletTabScreen() {
  const { role } = useNaura();

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <View style={styles.mintHeaderBg} />
      <NauraTopBar />

      {role === 'mitra_antar' ? (
        <ScrollView contentContainerStyle={styles.scroll}>
          <Text style={styles.title}>Pendapatan saya</Text>
          <Text style={styles.sub}>
            Angka tampil setelah aturan bayar ditetapkan.
          </Text>

          <View style={styles.card}>
            <Text style={styles.label}>Pendapatan</Text>
            <Text style={styles.amount}>{formatRupiah(15000)}</Text>
          </View>

          <View style={styles.amberCard}>
            <Text style={styles.label}>Uang tunai harus disetor</Text>
            <Text style={styles.amount}>{formatRupiah(65000)}</Text>
          </View>

          <Text style={styles.sectionTitle}>Riwayat</Text>
          <View style={styles.card}>
            <Text style={styles.emptyTitle}>Belum ada riwayat</Text>
            <Text style={styles.sub}>
              Antaran yang selesai muncul di sini.
            </Text>
          </View>

          <PrimaryButton title="Lihat rincian" onPress={() => {}} />
        </ScrollView>
      ) : role === 'penjual' ? (
        <ScrollView contentContainerStyle={styles.scroll}>
          <Text style={styles.title}>Pengiriman grosir</Text>
          <View style={styles.card}>
            <Text style={styles.cardTitle}>Beras · RT 03 (25 kg)</Text>
            <Text style={styles.sub}>
              Kuota penuh · Menunggu penjemputan Mitra Antar
            </Text>
          </View>
        </ScrollView>
      ) : role === 'admin' ? (
        <ScrollView contentContainerStyle={styles.scroll}>
          <Text style={styles.title}>Warga & Kelompok RT</Text>
          {['RT 04 / RW 03', 'RT 05 / RW 03', 'RT 06 / RW 03'].map((rt) => (
            <View key={rt} style={styles.card}>
              <Text style={styles.cardTitle}>{rt}</Text>
              <Text style={styles.sub}>Kelurahan Tegallega · Aktif</Text>
            </View>
          ))}
        </ScrollView>
      ) : (
        <ScrollView contentContainerStyle={styles.scroll}>
          <Text style={styles.title}>Dompet simulasi</Text>
          <Text style={styles.sub}>
            Transparansi biaya & penghematan patungan warga RT 05
          </Text>

          <View style={styles.balanceCard}>
            <Text style={styles.balanceLabel}>Saldo Simulasi</Text>
            <Text style={styles.balanceValue}>{formatRupiah(150000)}</Text>
            <Text style={styles.balanceSaved}>
              Total hemat patungan: {formatRupiah(18500)}
            </Text>
          </View>

          <Text style={styles.sectionTitle}>Riwayat Mutasi</Text>
          <View style={styles.card}>
            <Text style={styles.cardTitle}>Ikut Patungan Beras (2 kg)</Text>
            <Text style={styles.sub}>Status: Menunggu penutupan · -Rp26.000</Text>
          </View>
          <View style={styles.card}>
            <Text style={styles.cardTitle}>Patungan Telur (1 kg)</Text>
            <Text style={styles.sub}>Status: Selesai · -Rp27.500</Text>
          </View>
        </ScrollView>
      )}
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe: {
    flex: 1,
    backgroundColor: NauraColors.bgPage,
  },
  mintHeaderBg: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    height: 150,
    backgroundColor: NauraColors.bgTopMint,
  },
  scroll: {
    paddingHorizontal: 20,
    paddingBottom: 32,
    gap: 12,
  },
  title: {
    fontSize: 24,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
  sub: {
    fontSize: 13,
    color: NauraColors.textSecondary,
  },
  sectionTitle: {
    fontSize: 16,
    fontWeight: '700',
    color: NauraColors.textPrimary,
    marginTop: 4,
  },
  card: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.lg,
    padding: 16,
    borderWidth: 1,
    borderColor: NauraColors.border,
    gap: 4,
  },
  amberCard: {
    backgroundColor: NauraColors.accentOrangeSoft,
    borderRadius: NauraRadius.lg,
    padding: 16,
    borderWidth: 1,
    borderColor: NauraColors.accentOrangeBorder,
    gap: 4,
  },
  label: {
    fontSize: 12,
    fontWeight: '600',
    color: NauraColors.textSecondary,
  },
  amount: {
    fontSize: 24,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
  emptyTitle: {
    fontSize: 15,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  cardTitle: {
    fontSize: 15,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  balanceCard: {
    backgroundColor: NauraColors.primaryDark,
    borderRadius: NauraRadius.lg,
    padding: 20,
    gap: 6,
  },
  balanceLabel: {
    fontSize: 12,
    color: '#CBE7D7',
  },
  balanceValue: {
    fontSize: 28,
    fontWeight: '800',
    color: '#fff',
  },
  balanceSaved: {
    fontSize: 12,
    fontWeight: '700',
    color: '#FAD7A0',
    marginTop: 4,
  },
});
