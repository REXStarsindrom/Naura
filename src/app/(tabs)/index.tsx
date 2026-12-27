import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import React from 'react';
import {
  Image,
  ScrollView,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import {
  FloatingAIButton,
  NauraMintGradient,
  NauraTopBar,
  PrimaryButton,
  ProgressBar,
  StatBox,
  cardShadow,
  formatRupiah,
} from '@/components/naura-ui';
import { NauraImages, getProductImage } from '@/constants/naura-images';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';
import { WargaBerandaMode, useNaura } from '@/context/naura-context';

const QUICK_CATEGORIES = [
  { label: 'Beras', image: NauraImages.beras },
  { label: 'Telur', image: NauraImages.telur },
  { label: 'Minyak', image: NauraImages.minyak },
  { label: 'Gula', image: NauraImages.gula },
  { label: 'Tepung', image: NauraImages.tepung },
];

export default function BerandaScreen() {
  const { role } = useNaura();

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <NauraMintGradient height={230} />
      <NauraTopBar />

      {role === 'warga' && <WargaBeranda />}
      {role === 'mitra_antar' && <MitraAntarBeranda />}
      {role === 'penjual' && <PenjualBeranda />}
      {role === 'admin' && <AdminBeranda />}

      <FloatingAIButton />
    </SafeAreaView>
  );
}

function WargaBeranda() {
  const router = useRouter();
  const { berandaMode, setBerandaMode, patunganList } = useNaura();

  return (
    <ScrollView
      contentContainerStyle={styles.scroll}
      showsVerticalScrollIndicator={false}
    >
      {/* Phase 2 preview switcher for the 3 Figma Beranda states */}
      <View style={styles.modeSwitchRow}>
        {(
          [
            { key: 'berjalan', label: 'Patungan Berjalan' },
            { key: 'belum_ada', label: 'Belum Ada' },
            { key: 'ditutup', label: 'Ditutup' },
          ] as { key: WargaBerandaMode; label: string }[]
        ).map((m) => {
          const active = berandaMode === m.key;
          return (
            <TouchableOpacity
              key={m.key}
              style={[styles.modePill, active && styles.modePillActive]}
              onPress={() => setBerandaMode(m.key)}
            >
              <Text
                style={[styles.modePillText, active && styles.modePillTextActive]}
              >
                {m.label}
              </Text>
            </TouchableOpacity>
          );
        })}
      </View>

      {berandaMode === 'belum_ada' && (
        <>
          <Text style={styles.greeting}>Halo, Bu Rismay!</Text>

          <TouchableOpacity
            style={[styles.searchBar, cardShadow]}
            onPress={() => router.push('/chat-ai')}
          >
            <Ionicons name="search" size={19} color={NauraColors.textMuted} />
            <Text style={styles.searchPlaceholder}>
              Tulis barang dan jumlahnya...
            </Text>
            <View style={styles.searchDivider} />
            <Ionicons name="mic-outline" size={20} color={NauraColors.primary} />
          </TouchableOpacity>

          <View style={styles.heroCard}>
            <View style={styles.heroLeft}>
              <Text style={styles.heroKicker}>PATUNGAN MINGGU INI</Text>
              <Text style={styles.heroTitle}>Jadi yang{'\n'}pertama!</Text>
              <View style={styles.heroBadge}>
                <Text style={styles.heroBadgeText}>Di RT 05</Text>
              </View>
            </View>
            <Image
              source={NauraImages.heroBasket}
              style={styles.heroImage}
              resizeMode="cover"
            />
          </View>

          <Text style={styles.sectionTitle}>Mau belanja apa minggu ini?</Text>
          <View style={styles.catRow}>
            {QUICK_CATEGORIES.map((c) => (
              <TouchableOpacity
                key={c.label}
                style={styles.catItem}
                onPress={() => router.push('/katalog')}
              >
                <Image
                  source={c.image}
                  style={styles.catThumb}
                  resizeMode="cover"
                />
                <Text style={styles.catLabel}>{c.label}</Text>
              </TouchableOpacity>
            ))}
          </View>

          <View style={[styles.emptyCard, cardShadow]}>
            <Text style={styles.emptyTitle}>Belum ada patungan</Text>
            <Text style={styles.emptySub}>Ibu bisa jadi yang pertama.</Text>
            <View style={styles.freeFeeBadge}>
              <Text style={styles.freeFeeText}>
                Pembuka bebas biaya platform
              </Text>
            </View>
          </View>

          <TouchableOpacity
            style={styles.greenBanner}
            onPress={() => router.push('/katalog')}
          >
            <View>
              <Text style={styles.greenBannerTitle}>Buka patungan</Text>
              <Text style={styles.greenBannerSub}>Bebas biaya platform</Text>
            </View>
            <View style={styles.whiteChipBtn}>
              <Text style={styles.whiteChipText}>Mulai ›</Text>
            </View>
          </TouchableOpacity>
        </>
      )}

      {berandaMode === 'berjalan' && (
        <>
          <Text style={styles.greeting}>Pagi, Bu Rismay!</Text>
          <Text style={styles.countdown}>
            Tutup Kamis 20.00 · 1 hari 10 jam 20 menit lagi
          </Text>

          <TouchableOpacity
            style={[styles.searchBar, cardShadow]}
            onPress={() => router.push('/chat-ai')}
          >
            <Ionicons name="search" size={19} color={NauraColors.textMuted} />
            <Text style={styles.searchPlaceholder}>
              Beras 5 kg, telur 2 kg...
            </Text>
            <View style={styles.searchDivider} />
            <Ionicons name="mic-outline" size={20} color={NauraColors.primary} />
          </TouchableOpacity>

          <View style={styles.catRow}>
            {QUICK_CATEGORIES.map((c) => (
              <TouchableOpacity
                key={c.label}
                style={styles.catItem}
                onPress={() => router.push('/katalog')}
              >
                <Image
                  source={c.image}
                  style={styles.catThumb}
                  resizeMode="cover"
                />
                <Text style={styles.catLabel}>{c.label}</Text>
              </TouchableOpacity>
            ))}
          </View>

          <View style={styles.sectionHeader}>
            <Text style={styles.sectionTitle}>Patungan di RT 05</Text>
            <TouchableOpacity onPress={() => router.push('/katalog')}>
              <Text style={styles.seeAll}>Lihat semua</Text>
            </TouchableOpacity>
          </View>

          <View style={styles.grid2}>
            {patunganList.slice(0, 2).map((item) => (
              <View key={item.id} style={[styles.patunganCard, cardShadow]}>
                <Image
                  source={getProductImage(item.name)}
                  style={styles.patunganImg}
                  resizeMode="cover"
                />
                <Text style={styles.patunganTitle}>{item.name}</Text>
                <Text style={styles.patunganSub}>
                  Kurang {item.targetQty - item.collectedQty} {item.unit} lagi
                </Text>
                <Text style={styles.patunganQty}>
                  {item.collectedQty}/{item.targetQty} {item.unit}
                </Text>
                <ProgressBar
                  current={item.collectedQty}
                  target={item.targetQty}
                  height={5}
                />
                <TouchableOpacity
                  style={styles.ikutBtn}
                  onPress={() => router.push(`/patungan/${item.id}`)}
                >
                  <Text style={styles.ikutBtnText}>IKUT</Text>
                </TouchableOpacity>
              </View>
            ))}
          </View>

          <TouchableOpacity
            style={styles.greenBanner}
            onPress={() => router.push('/(tabs)/orders')}
          >
            <View>
              <Text style={styles.greenBannerTitle}>Pesanan saya</Text>
              <Text style={styles.greenBannerSub}>1 selesai</Text>
            </View>
            <View style={styles.whiteChipBtn}>
              <Text style={styles.whiteChipText}>Lihat ›</Text>
            </View>
          </TouchableOpacity>
        </>
      )}

      {berandaMode === 'ditutup' && (
        <>
          <Text style={styles.greeting}>Belanja minggu ini{'\n'}sudah tutup</Text>
          <Text style={styles.subtitle}>
            Bisa pesan lagi Senin pukul 00.00 WIB
          </Text>

          <View style={[styles.mapCard, cardShadow]}>
            <View style={styles.liveRow}>
              <View style={styles.liveBadge}>
                <Text style={styles.liveText}>● LIVE</Text>
              </View>
              <Text style={styles.mapEta}>1,2 km · ± 9 menit</Text>
            </View>
            <View style={styles.mapGraphic}>
              <Ionicons name="bicycle" size={32} color={NauraColors.primary} />
              <Text style={styles.mapNote}>Rute Kurir Menuju RT 05</Text>
            </View>
            <Text style={styles.cardLabel}>Pesanan Ibu · 2 barang</Text>
            <Text style={styles.cardTitle}>Kurir menuju Rumah Bu Sari</Text>
            <View style={styles.stepperRow}>
              <Text style={styles.stepDone}>● Dipesan</Text>
              <Text style={styles.stepDone}>● Dikemas</Text>
              <Text style={styles.stepActive}>● Di jalan</Text>
            </View>
          </View>

          <View style={[styles.pickupCard, cardShadow]}>
            <View style={styles.pickupIconBox}>
              <Ionicons name="home-outline" size={20} color={NauraColors.primary} />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={styles.pickupTitle}>Rumah Bu Sari</Text>
              <Text style={styles.pickupSub}>
                Sabtu, 09.00–12.00 · Jl. Melati No. 12, RT 05
              </Text>
            </View>
          </View>

          <TouchableOpacity
            style={styles.greenBanner}
            onPress={() => router.push('/(tabs)/orders')}
          >
            <View>
              <Text style={styles.greenBannerTitle}>2 barang</Text>
              <Text style={styles.greenBannerSub}>Sabtu, 09.00–12.00</Text>
            </View>
            <View style={styles.whiteChipBtn}>
              <Text style={styles.whiteChipText}>Cara ambil ›</Text>
            </View>
          </TouchableOpacity>
        </>
      )}
    </ScrollView>
  );
}

function MitraAntarBeranda() {
  const router = useRouter();
  return (
    <ScrollView contentContainerStyle={styles.scroll}>
      <Text style={styles.greeting}>Tugas hari ini</Text>
      <Text style={styles.subtitle}>Jadwal antar: — (belum ditentukan)</Text>

      <View style={styles.statRow}>
        <StatBox value={2} label="Perlu diantar" />
        <StatBox value={0} label="Selesai" />
      </View>

      <Text style={styles.sectionTitle}>Urutan antar</Text>

      <TouchableOpacity
        style={[styles.listCard, cardShadow]}
        onPress={() => router.push('/mitra-antar-detail')}
      >
        <View style={{ flex: 1 }}>
          <Text style={styles.listTitle}>1 · Bu Rismay</Text>
          <Text style={styles.listSub}>Beras · 1 barang</Text>
        </View>
        <View style={styles.codBadge}>
          <Text style={styles.codText}>COD</Text>
        </View>
      </TouchableOpacity>

      <TouchableOpacity
        style={[styles.listCard, cardShadow]}
        onPress={() => router.push('/mitra-antar-detail')}
      >
        <View style={{ flex: 1 }}>
          <Text style={styles.listTitle}>2 · Bu Sari</Text>
          <Text style={styles.listSub}>Telur · 1 barang</Text>
        </View>
        <View style={styles.paidBadge}>
          <Text style={styles.paidText}>Sudah bayar</Text>
        </View>
      </TouchableOpacity>

      <View style={[styles.listCard, cardShadow]}>
        <View>
          <Text style={styles.listTitle}>Pendapatan & setoran</Text>
          <Text style={styles.listSub}>Rp15.000 · Setoran tunai Rp65.000</Text>
        </View>
      </View>

      <View style={{ marginTop: 8 }}>
        <PrimaryButton
          title="Mulai antar"
          onPress={() => router.push('/mitra-antar-detail')}
        />
      </View>
    </ScrollView>
  );
}

function PenjualBeranda() {
  const router = useRouter();
  return (
    <ScrollView contentContainerStyle={styles.scroll}>
      <Text style={styles.greeting}>Penggilingan Sri Rejeki</Text>
      <Text style={styles.subtitle}>Mitra pemasok beras</Text>

      <View style={styles.statRow}>
        <StatBox value={1} label="Perlu dikirim" />
        <StatBox value={1} label="Menunggu kuota" />
        <StatBox value={2} label="Barang aktif" />
      </View>

      <Text style={styles.sectionTitle}>Pesanan patungan masuk</Text>

      <View style={[styles.listCardCol, cardShadow]}>
        <View style={styles.rowBetween}>
          <View>
            <Text style={styles.listTitle}>Beras · RT 03</Text>
            <Text style={styles.listSub}>25 dari 25 kg · Rp325.000</Text>
          </View>
          <View style={styles.paidBadge}>
            <Text style={styles.paidText}>Kuota penuh</Text>
          </View>
        </View>
        <PrimaryButton
          title="Siapkan pengiriman"
          onPress={() => router.push('/(tabs)/wallet')}
        />
      </View>

      <View style={[styles.listCardCol, cardShadow]}>
        <View style={styles.rowBetween}>
          <View>
            <Text style={styles.listTitle}>Beras · RT 05</Text>
            <Text style={styles.listSub}>17 dari 25 kg · Tutup Kamis 20.00</Text>
          </View>
        </View>
        <ProgressBar current={17} target={25} height={6} />
      </View>

      <Text style={styles.sectionTitle}>Barang grosir saya</Text>
      <View style={[styles.listCard, cardShadow]}>
        <Text style={styles.listTitle}>Beras</Text>
        <Text style={styles.listSub}>{formatRupiah(13000)}/kg · min. 25 kg</Text>
      </View>

      <TouchableOpacity
        style={styles.dashedBtn}
        onPress={() => router.push('/mitra-tambah-barang')}
      >
        <Text style={styles.dashedBtnText}>+ Tambah barang</Text>
      </TouchableOpacity>
    </ScrollView>
  );
}

function AdminBeranda() {
  const router = useRouter();
  const { approvals } = useNaura();
  const pendingCount = approvals.filter((a) => a.status === 'pending').length;

  return (
    <ScrollView contentContainerStyle={styles.scroll}>
      <Text style={styles.greeting}>Pengawasan RT 05</Text>
      <Text style={styles.subtitle}>
        Prinsip NAURA: AI mengerjakan, warga memutuskan
      </Text>

      <View style={styles.statRow}>
        <StatBox value={pendingCount} label="Perlu ACC" />
        <StatBox value={18} label="Warga aktif" />
        <StatBox value={2} label="Patungan buka" />
      </View>

      <TouchableOpacity
        style={styles.greenBanner}
        onPress={() => router.push('/persetujuan')}
      >
        <View>
          <Text style={styles.greenBannerTitle}>
            Gerbang Persetujuan Manusia
          </Text>
          <Text style={styles.greenBannerSub}>
            {pendingCount} rekomendasi AI menunggu keputusan
          </Text>
        </View>
        <View style={styles.whiteChipBtn}>
          <Text style={styles.whiteChipText}>Tinjau ›</Text>
        </View>
      </TouchableOpacity>

      <Text style={[styles.sectionTitle, { marginTop: 8 }]}>
        Aktivitas Terbaru
      </Text>
      <View style={[styles.listCard, cardShadow]}>
        <View>
          <Text style={styles.listTitle}>Patungan Beras RT 05</Text>
          <Text style={styles.listSub}>15/25 kg terkumpul · Agen Belanja</Text>
        </View>
      </View>
      <View style={[styles.listCard, cardShadow]}>
        <View>
          <Text style={styles.listTitle}>Penutupan Beras RT 03</Text>
          <Text style={styles.listSub}>Menunggu ACC penugasan Mitra Antar</Text>
        </View>
      </View>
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
    paddingBottom: 92,
    gap: 14,
  },
  modeSwitchRow: {
    flexDirection: 'row',
    gap: 6,
  },
  modePill: {
    paddingHorizontal: 10,
    paddingVertical: 5,
    borderRadius: NauraRadius.pill,
    backgroundColor: 'rgba(255,255,255,0.75)',
  },
  modePillActive: {
    backgroundColor: NauraColors.primary,
  },
  modePillText: {
    fontSize: 11,
    fontWeight: '600',
    color: NauraColors.primaryDark,
  },
  modePillTextActive: {
    color: '#fff',
  },
  greeting: {
    fontSize: 28,
    fontWeight: '800',
    color: NauraColors.textPrimary,
    letterSpacing: -0.4,
  },
  subtitle: {
    fontSize: 13,
    color: NauraColors.textSecondary,
    marginTop: -8,
  },
  countdown: {
    fontSize: 12,
    fontWeight: '700',
    color: NauraColors.primaryDark,
    marginTop: -8,
  },
  searchBar: {
    height: 52,
    borderRadius: NauraRadius.lg,
    backgroundColor: NauraColors.surface,
    flexDirection: 'row',
    alignItems: 'center',
    paddingHorizontal: 16,
    gap: 10,
  },
  searchPlaceholder: {
    flex: 1,
    fontSize: 13,
    color: NauraColors.textMuted,
  },
  searchDivider: {
    width: 1,
    height: 22,
    backgroundColor: NauraColors.border,
  },
  heroCard: {
    backgroundColor: '#12533D',
    borderRadius: NauraRadius.xl,
    overflow: 'hidden',
    flexDirection: 'row',
    alignItems: 'center',
    height: 150,
  },
  heroLeft: {
    flex: 1,
    paddingLeft: 18,
    paddingVertical: 16,
  },
  heroKicker: {
    fontSize: 10,
    fontWeight: '700',
    color: '#CBE7D7',
    letterSpacing: 0.7,
  },
  heroTitle: {
    fontSize: 22,
    fontWeight: '800',
    color: '#fff',
    marginTop: 4,
    lineHeight: 26,
  },
  heroBadge: {
    marginTop: 12,
    alignSelf: 'flex-start',
    backgroundColor: '#F9C332',
    paddingHorizontal: 16,
    paddingVertical: 6,
    borderRadius: NauraRadius.md,
  },
  heroBadgeText: {
    color: NauraColors.textPrimary,
    fontSize: 12,
    fontWeight: '800',
  },
  heroImage: {
    width: 155,
    height: 150,
  },
  sectionHeader: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  sectionTitle: {
    fontSize: 17,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
  seeAll: {
    fontSize: 13,
    fontWeight: '700',
    color: NauraColors.primary,
  },
  catRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
  },
  catItem: {
    alignItems: 'center',
    gap: 6,
    width: '18.5%',
  },
  catThumb: {
    width: 58,
    height: 58,
    borderRadius: 14,
  },
  catLabel: {
    fontSize: 12,
    fontWeight: '600',
    color: NauraColors.textPrimary,
  },
  emptyCard: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.xl,
    padding: 18,
    gap: 6,
  },
  emptyTitle: {
    fontSize: 17,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
  emptySub: {
    fontSize: 13,
    color: NauraColors.textSecondary,
  },
  freeFeeBadge: {
    marginTop: 8,
    backgroundColor: NauraColors.primarySoft,
    paddingHorizontal: 14,
    paddingVertical: 10,
    borderRadius: NauraRadius.md,
    alignItems: 'center',
  },
  freeFeeText: {
    fontSize: 12,
    fontWeight: '700',
    color: NauraColors.primaryDark,
  },
  grid2: {
    flexDirection: 'row',
    gap: 12,
  },
  patunganCard: {
    flex: 1,
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.xl,
    padding: 10,
    gap: 5,
  },
  patunganImg: {
    width: '100%',
    height: 124,
    borderRadius: 14,
    marginBottom: 4,
  },
  patunganTitle: {
    fontSize: 16,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
  patunganSub: {
    fontSize: 11,
    color: NauraColors.textSecondary,
  },
  patunganQty: {
    fontSize: 15,
    fontWeight: '800',
    color: NauraColors.primaryDark,
    marginTop: 2,
  },
  ikutBtn: {
    marginTop: 6,
    height: 38,
    borderRadius: 10,
    borderWidth: 1.5,
    borderColor: NauraColors.primary,
    alignItems: 'center',
    justifyContent: 'center',
  },
  ikutBtnText: {
    fontSize: 12,
    fontWeight: '800',
    color: NauraColors.primary,
  },
  greenBanner: {
    backgroundColor: NauraColors.primary,
    borderRadius: NauraRadius.xl,
    padding: 16,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
  },
  greenBannerTitle: {
    color: '#fff',
    fontSize: 16,
    fontWeight: '800',
  },
  greenBannerSub: {
    color: '#D4ECE0',
    fontSize: 12,
    marginTop: 2,
  },
  whiteChipBtn: {
    backgroundColor: '#fff',
    paddingHorizontal: 22,
    paddingVertical: 11,
    borderRadius: NauraRadius.md,
  },
  whiteChipText: {
    color: NauraColors.primaryDark,
    fontWeight: '800',
    fontSize: 13,
  },
  mapCard: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.xl,
    padding: 14,
    gap: 8,
  },
  liveRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  liveBadge: {
    backgroundColor: NauraColors.primarySoft,
    paddingHorizontal: 8,
    paddingVertical: 3,
    borderRadius: NauraRadius.pill,
  },
  liveText: {
    fontSize: 11,
    fontWeight: '700',
    color: NauraColors.primary,
  },
  mapEta: {
    fontSize: 12,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  mapGraphic: {
    height: 110,
    borderRadius: NauraRadius.md,
    backgroundColor: NauraColors.primarySoft,
    alignItems: 'center',
    justifyContent: 'center',
    gap: 6,
  },
  mapNote: {
    fontSize: 12,
    fontWeight: '600',
    color: NauraColors.primaryDark,
  },
  cardLabel: {
    fontSize: 11,
    color: NauraColors.textSecondary,
  },
  cardTitle: {
    fontSize: 16,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  stepperRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    marginTop: 4,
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
  pickupCard: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.xl,
    padding: 14,
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
  },
  pickupIconBox: {
    width: 40,
    height: 40,
    borderRadius: 12,
    backgroundColor: NauraColors.primarySoft,
    alignItems: 'center',
    justifyContent: 'center',
  },
  pickupTitle: {
    fontSize: 14,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  pickupSub: {
    fontSize: 12,
    color: NauraColors.textSecondary,
  },
  statRow: {
    flexDirection: 'row',
    gap: 10,
  },
  listCard: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.lg,
    padding: 14,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
  },
  listCardCol: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.lg,
    padding: 14,
    gap: 10,
  },
  rowBetween: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  listTitle: {
    fontSize: 15,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  listSub: {
    fontSize: 12,
    color: NauraColors.textSecondary,
    marginTop: 2,
  },
  codBadge: {
    backgroundColor: NauraColors.accentOrangeSoft,
    paddingHorizontal: 10,
    paddingVertical: 4,
    borderRadius: NauraRadius.pill,
  },
  codText: {
    color: NauraColors.accentOrange,
    fontSize: 11,
    fontWeight: '700',
  },
  paidBadge: {
    backgroundColor: NauraColors.primarySoft,
    paddingHorizontal: 10,
    paddingVertical: 4,
    borderRadius: NauraRadius.pill,
  },
  paidText: {
    color: NauraColors.primary,
    fontSize: 11,
    fontWeight: '700',
  },
  dashedBtn: {
    height: 48,
    borderRadius: NauraRadius.md,
    borderWidth: 1.5,
    borderStyle: 'dashed',
    borderColor: NauraColors.primary,
    alignItems: 'center',
    justifyContent: 'center',
  },
  dashedBtnText: {
    fontSize: 14,
    fontWeight: '700',
    color: NauraColors.primary,
  },
});
