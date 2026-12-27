import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import React, { useState } from 'react';
import {
  Image,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  TouchableOpacity,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import {
  NauraMintGradient,
  NauraTopBar,
  PrimaryButton,
  ProgressBar,
  cardShadow,
  formatRupiah,
} from '@/components/naura-ui';
import { getProductImage } from '@/constants/naura-images';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';
import { useNaura } from '@/context/naura-context';

export default function OrdersTabScreen() {
  const { role } = useNaura();

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <NauraMintGradient height={210} />
      <NauraTopBar />

      {role === 'warga' && <WargaOrders />}
      {role === 'mitra_antar' && <MitraAntarTasks />}
      {role === 'penjual' && <PenjualKatalog />}
      {role === 'admin' && <AdminApprovalsPreview />}
    </SafeAreaView>
  );
}

function WargaOrders() {
  const [tab, setTab] = useState<'berjalan' | 'selesai'>('berjalan');

  return (
    <ScrollView contentContainerStyle={styles.scroll}>
      <Text style={styles.title}>Pesanan saya</Text>

      <View style={[styles.tabRow, cardShadow]}>
        <TouchableOpacity
          style={[styles.tabPill, tab === 'berjalan' && styles.tabPillActive]}
          onPress={() => setTab('berjalan')}
        >
          <Text
            style={[styles.tabText, tab === 'berjalan' && styles.tabTextActive]}
          >
            Berjalan (2)
          </Text>
        </TouchableOpacity>
        <TouchableOpacity
          style={[styles.tabPill, tab === 'selesai' && styles.tabPillActive]}
          onPress={() => setTab('selesai')}
        >
          <Text
            style={[styles.tabText, tab === 'selesai' && styles.tabTextActive]}
          >
            Selesai (1)
          </Text>
        </TouchableOpacity>
      </View>

      {tab === 'berjalan' ? (
        <>
          <View style={[styles.card, cardShadow]}>
            <Text style={styles.cardTitle}>Kurir menuju Rumah Bu Sari</Text>
            <Text style={styles.cardSub}>2 barang · Sabtu, 09.00–12.00</Text>
            <View style={styles.stepperRow}>
              <Text style={styles.stepDone}>● Dipesan</Text>
              <Text style={styles.stepDone}>● Dikemas</Text>
              <Text style={styles.stepActive}>● Di jalan</Text>
            </View>
            <PrimaryButton title="Lacak kurir" onPress={() => {}} />
            <Text style={styles.caption}>
              Diambil di Jl. Melati No. 12, RT 05
            </Text>
          </View>

          <View style={[styles.card, cardShadow]}>
            <View style={styles.rowLeft}>
              <Image
                source={getProductImage('Beras')}
                style={styles.thumbImg}
                resizeMode="cover"
              />
              <View style={{ flex: 1 }}>
                <Text style={styles.cardTitle}>Beras · 2 kg</Text>
                <Text style={styles.priceText}>{formatRupiah(26000)}</Text>
                <Text style={styles.cardSub}>Menunggu patungan penuh</Text>
              </View>
            </View>
            <ProgressBar current={17} target={25} height={6} />
            <View style={styles.rowBetween}>
              <Text style={styles.cardSub}>17 dari 25 kg</Text>
              <Text style={styles.deadlineText}>Tutup Kamis 20.00</Text>
            </View>
          </View>
        </>
      ) : (
        <View style={[styles.card, cardShadow]}>
          <View style={styles.rowBetween}>
            <View style={styles.rowLeft}>
              <Image
                source={getProductImage('Telur')}
                style={styles.thumbImg}
                resizeMode="cover"
              />
              <View>
                <Text style={styles.cardTitle}>Telur · 1 kg</Text>
                <Text style={styles.cardSub}>Sudah diambil</Text>
              </View>
            </View>
            <View style={styles.doneBadge}>
              <Text style={styles.doneBadgeText}>Selesai</Text>
            </View>
          </View>
        </View>
      )}
    </ScrollView>
  );
}

function MitraAntarTasks() {
  const router = useRouter();
  return (
    <ScrollView contentContainerStyle={styles.scroll}>
      <Text style={styles.title}>Daftar tugas antar</Text>
      <TouchableOpacity
        style={[styles.card, cardShadow]}
        onPress={() => router.push('/mitra-antar-detail')}
      >
        <View style={styles.rowBetween}>
          <View>
            <Text style={styles.cardTitle}>1 · Bu Rismay (CONTOH-001)</Text>
            <Text style={styles.cardSub}>Beras 5 kg · RT 05</Text>
          </View>
          <View style={styles.codBadge}>
            <Text style={styles.codText}>COD</Text>
          </View>
        </View>
      </TouchableOpacity>
      <TouchableOpacity
        style={[styles.card, cardShadow]}
        onPress={() => router.push('/mitra-antar-detail')}
      >
        <View style={styles.rowBetween}>
          <View>
            <Text style={styles.cardTitle}>2 · Bu Sari (CONTOH-002)</Text>
            <Text style={styles.cardSub}>Telur 1 kg · RT 05</Text>
          </View>
          <View style={styles.doneBadge}>
            <Text style={styles.doneBadgeText}>Sudah bayar</Text>
          </View>
        </View>
      </TouchableOpacity>
    </ScrollView>
  );
}

function PenjualKatalog() {
  const router = useRouter();
  const [query, setQuery] = useState('');
  const items = [
    { id: '1', name: 'Beras', price: 'Rp13.000 / kg', min: '25 kg' },
    { id: '2', name: 'Telur', price: 'Rp27.500 / kg', min: '15 kg' },
  ].filter((i) => i.name.toLowerCase().includes(query.toLowerCase()));

  return (
    <ScrollView contentContainerStyle={styles.scroll}>
      <Text style={styles.title}>Katalog sembako</Text>
      <Text style={styles.cardSub}>2 barang sudah Anda daftarkan</Text>

      <View style={[styles.searchBox, cardShadow]}>
        <Ionicons name="search" size={18} color={NauraColors.textMuted} />
        <TextInput
          style={{ flex: 1, fontSize: 14, color: NauraColors.textPrimary }}
          value={query}
          onChangeText={setQuery}
          placeholder="Cari barang..."
          placeholderTextColor={NauraColors.textMuted}
        />
      </View>

      {items.map((item) => (
        <View key={item.id} style={[styles.card, cardShadow]}>
          <View style={styles.rowLeft}>
            <Image
              source={getProductImage(item.name)}
              style={styles.thumbImg}
              resizeMode="cover"
            />
            <View style={{ flex: 1 }}>
              <Text style={styles.cardTitle}>{item.name}</Text>
              <Text style={styles.priceText}>{item.price}</Text>
              <Text style={styles.cardSub}>Minimal patungan {item.min}</Text>
            </View>
            <View style={styles.doneBadge}>
              <Text style={styles.doneBadgeText}>Aktif</Text>
            </View>
          </View>
        </View>
      ))}

      <PrimaryButton
        title="+ Tambah barang"
        onPress={() => router.push('/mitra-tambah-barang')}
      />
    </ScrollView>
  );
}

function AdminApprovalsPreview() {
  const router = useRouter();
  const { approvals, resolveApproval } = useNaura();

  return (
    <ScrollView contentContainerStyle={styles.scroll}>
      <View style={styles.rowBetween}>
        <Text style={styles.title}>Persetujuan AI</Text>
        <TouchableOpacity onPress={() => router.push('/persetujuan')}>
          <Text style={styles.link}>Layar penuh ›</Text>
        </TouchableOpacity>
      </View>

      {approvals.map((apr) => (
        <View key={apr.id} style={[styles.card, cardShadow]}>
          <Text style={styles.agentBadge}>{apr.agent}</Text>
          <Text style={styles.cardTitle}>{apr.title}</Text>
          <Text style={styles.cardSub}>{apr.summary}</Text>
          {apr.status === 'pending' ? (
            <View style={{ flexDirection: 'row', gap: 10, marginTop: 6 }}>
              <TouchableOpacity
                style={styles.rejectBtn}
                onPress={() => resolveApproval(apr.id, 'rejected')}
              >
                <Text style={styles.rejectText}>Tolak</Text>
              </TouchableOpacity>
              <TouchableOpacity
                style={styles.approveBtn}
                onPress={() => resolveApproval(apr.id, 'approved')}
              >
                <Text style={styles.approveText}>Setujui (ACC)</Text>
              </TouchableOpacity>
            </View>
          ) : (
            <Text style={styles.priceText}>
              Status: {apr.status === 'approved' ? 'Disetujui' : 'Ditolak'}
            </Text>
          )}
        </View>
      ))}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  safe: {
    flex: 1,
    backgroundColor: NauraColors.bgPage,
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
  tabRow: {
    flexDirection: 'row',
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.pill,
    padding: 4,
  },
  tabPill: {
    flex: 1,
    height: 40,
    borderRadius: NauraRadius.pill,
    alignItems: 'center',
    justifyContent: 'center',
  },
  tabPillActive: {
    backgroundColor: NauraColors.primary,
  },
  tabText: {
    fontSize: 13,
    fontWeight: '700',
    color: NauraColors.textSecondary,
  },
  tabTextActive: {
    color: '#fff',
  },
  card: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.xl,
    padding: 16,
    gap: 8,
  },
  thumbImg: {
    width: 56,
    height: 56,
    borderRadius: 12,
  },
  cardTitle: {
    fontSize: 15,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  cardSub: {
    fontSize: 12,
    color: NauraColors.textSecondary,
  },
  priceText: {
    fontSize: 14,
    fontWeight: '700',
    color: NauraColors.primary,
  },
  deadlineText: {
    fontSize: 12,
    fontWeight: '700',
    color: NauraColors.accentOrange,
  },
  caption: {
    fontSize: 11,
    color: NauraColors.textMuted,
    textAlign: 'center',
  },
  stepperRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    marginVertical: 4,
  },
  stepDone: {
    fontSize: 12,
    fontWeight: '700',
    color: NauraColors.primary,
  },
  stepActive: {
    fontSize: 12,
    fontWeight: '700',
    color: NauraColors.accentOrange,
  },
  rowBetween: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  rowLeft: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
  },
  doneBadge: {
    backgroundColor: NauraColors.primarySoft,
    paddingHorizontal: 10,
    paddingVertical: 4,
    borderRadius: NauraRadius.pill,
  },
  doneBadgeText: {
    fontSize: 11,
    fontWeight: '700',
    color: NauraColors.primary,
  },
  codBadge: {
    backgroundColor: NauraColors.accentOrangeSoft,
    paddingHorizontal: 10,
    paddingVertical: 4,
    borderRadius: NauraRadius.pill,
  },
  codText: {
    fontSize: 11,
    fontWeight: '700',
    color: NauraColors.accentOrange,
  },
  searchBox: {
    height: 46,
    borderRadius: NauraRadius.md,
    backgroundColor: NauraColors.surface,
    flexDirection: 'row',
    alignItems: 'center',
    paddingHorizontal: 12,
    gap: 8,
  },
  link: {
    fontSize: 13,
    fontWeight: '700',
    color: NauraColors.primary,
  },
  agentBadge: {
    alignSelf: 'flex-start',
    fontSize: 11,
    fontWeight: '700',
    color: NauraColors.primary,
    backgroundColor: NauraColors.primarySoft,
    paddingHorizontal: 8,
    paddingVertical: 3,
    borderRadius: NauraRadius.pill,
  },
  approveBtn: {
    flex: 1,
    height: 40,
    borderRadius: NauraRadius.sm,
    backgroundColor: NauraColors.primary,
    alignItems: 'center',
    justifyContent: 'center',
  },
  approveText: {
    color: '#fff',
    fontWeight: '700',
    fontSize: 13,
  },
  rejectBtn: {
    flex: 1,
    height: 40,
    borderRadius: NauraRadius.sm,
    borderWidth: 1,
    borderColor: NauraColors.danger,
    alignItems: 'center',
    justifyContent: 'center',
  },
  rejectText: {
    color: NauraColors.danger,
    fontWeight: '700',
    fontSize: 13,
  },
});
