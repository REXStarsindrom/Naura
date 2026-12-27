import { Ionicons } from '@expo/vector-icons';
import { useLocalSearchParams, useRouter } from 'expo-router';
import React, { useState } from 'react';
import {
  Alert,
  Image,
  ScrollView,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import {
  PrimaryButton,
  ProgressBar,
  cardShadow,
  formatRupiah,
} from '@/components/naura-ui';
import { NauraImages, getProductImage } from '@/constants/naura-images';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';
import { useNaura } from '@/context/naura-context';

export default function IkutPatunganScreen() {
  const router = useRouter();
  const { id } = useLocalSearchParams<{ id: string }>();
  const { patunganList, joinPatungan } = useNaura();
  const item = patunganList.find((p) => p.id === id) ?? patunganList[0];

  const [qty, setQty] = useState(2);
  const total = qty * item.groupPrice;

  const handleJoin = () => {
    joinPatungan(item.id, qty);
    Alert.alert(
      'Pengajuan Dicatat',
      `Ikut patungan ${item.name} ${qty} ${item.unit} (${formatRupiah(total)}) berhasil dicatat.`,
      [{ text: 'OK', onPress: () => router.back() }]
    );
  };

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <ScrollView contentContainerStyle={styles.scroll}>
        <View style={styles.heroBox}>
          <Image
            source={
              item.name === 'Beras'
                ? NauraImages.berasHero
                : getProductImage(item.name)
            }
            style={styles.heroImg}
            resizeMode="cover"
          />
          <TouchableOpacity
            style={[styles.backBtn, cardShadow]}
            onPress={() => router.back()}
          >
            <Ionicons
              name="chevron-back"
              size={22}
              color={NauraColors.textPrimary}
            />
          </TouchableOpacity>
        </View>

        <View style={styles.sheet}>
          <Text style={styles.title}>{item.name}</Text>
          <Text style={styles.seller}>{item.seller}</Text>
          <Text style={styles.price}>
            {formatRupiah(item.groupPrice)}{' '}
            <Text style={styles.unit}>/ {item.unit}</Text>
          </Text>

          <View style={styles.progressWrap}>
            <Text style={styles.progressText}>
              {item.collectedQty} dari {item.targetQty} {item.unit} terkumpul
            </Text>
            <ProgressBar
              current={item.collectedQty}
              target={item.targetQty}
              height={7}
            />
            <Text style={styles.deadline}>{item.deadlineText}</Text>
          </View>

          <Text style={styles.sectionLabel}>Jumlah untuk Ibu</Text>
          <View style={[styles.stepperCard, cardShadow]}>
            <TouchableOpacity
              style={[styles.stepBtn, cardShadow]}
              onPress={() => setQty((q) => Math.max(1, q - 1))}
            >
              <Text style={styles.stepBtnText}>−</Text>
            </TouchableOpacity>
            <Text style={styles.qtyValue}>
              {qty} {item.unit}
            </Text>
            <TouchableOpacity
              style={[styles.stepBtn, styles.stepBtnAdd]}
              onPress={() => setQty((q) => Math.min(10, q + 1))}
            >
              <Text style={[styles.stepBtnText, { color: '#fff' }]}>+</Text>
            </TouchableOpacity>
          </View>

          <View style={styles.pickupBox}>
            <Text style={styles.pickupTitle}>Ambil di {item.pickupPlace}</Text>
            <Text style={styles.pickupSub}>{item.pickupTime}</Text>
          </View>

          <View style={styles.totalRow}>
            <Text style={styles.totalLabel}>Total</Text>
            <Text style={styles.totalValue}>{formatRupiah(total)}</Text>
          </View>

          <PrimaryButton
            title={`Ikut patungan ${qty} ${item.unit}`}
            onPress={handleJoin}
          />
        </View>
      </ScrollView>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe: {
    flex: 1,
    backgroundColor: NauraColors.surface,
  },
  scroll: {
    paddingBottom: 32,
  },
  heroBox: {
    height: 250,
    backgroundColor: '#E7E3D9',
  },
  heroImg: {
    width: '100%',
    height: '100%',
  },
  backBtn: {
    position: 'absolute',
    top: 16,
    left: 20,
    width: 42,
    height: 42,
    borderRadius: 14,
    backgroundColor: NauraColors.surface,
    alignItems: 'center',
    justifyContent: 'center',
  },
  sheet: {
    marginTop: -24,
    borderTopLeftRadius: 28,
    borderTopRightRadius: 28,
    backgroundColor: NauraColors.surface,
    paddingHorizontal: 22,
    paddingTop: 24,
    gap: 12,
  },
  title: {
    fontSize: 26,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
  seller: {
    fontSize: 13,
    color: NauraColors.textSecondary,
    marginTop: -8,
  },
  price: {
    fontSize: 20,
    fontWeight: '800',
    color: NauraColors.primary,
  },
  unit: {
    fontSize: 14,
    fontWeight: '700',
    color: NauraColors.primary,
  },
  progressWrap: {
    gap: 6,
    marginVertical: 4,
  },
  progressText: {
    fontSize: 12,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  deadline: {
    fontSize: 12,
    fontWeight: '700',
    color: NauraColors.accentOrange,
  },
  sectionLabel: {
    fontSize: 14,
    fontWeight: '700',
    color: NauraColors.textPrimary,
    marginTop: 6,
  },
  stepperCard: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    backgroundColor: '#FBFBF9',
    borderRadius: NauraRadius.lg,
    padding: 10,
  },
  stepBtn: {
    width: 44,
    height: 44,
    borderRadius: 12,
    backgroundColor: NauraColors.surface,
    alignItems: 'center',
    justifyContent: 'center',
  },
  stepBtnAdd: {
    backgroundColor: NauraColors.primary,
  },
  stepBtnText: {
    fontSize: 22,
    fontWeight: '700',
    color: NauraColors.primary,
  },
  qtyValue: {
    fontSize: 18,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
  pickupBox: {
    backgroundColor: NauraColors.primarySoft,
    borderRadius: NauraRadius.lg,
    padding: 14,
    gap: 2,
  },
  pickupTitle: {
    fontSize: 14,
    fontWeight: '700',
    color: NauraColors.primaryDark,
  },
  pickupSub: {
    fontSize: 12,
    color: NauraColors.textSecondary,
  },
  totalRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    marginTop: 6,
  },
  totalLabel: {
    fontSize: 15,
    fontWeight: '600',
    color: NauraColors.textSecondary,
  },
  totalValue: {
    fontSize: 22,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
});
