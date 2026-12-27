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
  ProgressBar,
  cardShadow,
  formatRupiah,
} from '@/components/naura-ui';
import { getProductImage } from '@/constants/naura-images';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';
import { useNaura } from '@/context/naura-context';

export default function KatalogScreen() {
  const router = useRouter();
  const { patunganList } = useNaura();
  const [viewMode, setViewMode] = useState<'grid' | 'list'>('grid');
  const [query, setQuery] = useState('');

  const filtered = patunganList.filter((item) =>
    item.name.toLowerCase().includes(query.toLowerCase())
  );

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <NauraMintGradient height={180} />
      <View style={styles.header}>
        <TouchableOpacity
          style={[styles.backBtn, cardShadow]}
          onPress={() => router.back()}
        >
          <Ionicons name="chevron-back" size={22} color={NauraColors.textPrimary} />
        </TouchableOpacity>
        <Text style={styles.headerTitle}>Katalog Patungan RT 05</Text>
        <View style={{ width: 40 }} />
      </View>

      <View style={styles.controls}>
        <View style={[styles.searchBox, cardShadow]}>
          <Ionicons name="search" size={18} color={NauraColors.textMuted} />
          <TextInput
            style={styles.searchInput}
            value={query}
            onChangeText={setQuery}
            placeholder="Cari sembako..."
            placeholderTextColor={NauraColors.textMuted}
          />
        </View>

        <View style={styles.toggleRow}>
          <View style={[styles.segmented, cardShadow]}>
            <TouchableOpacity
              style={[styles.segBtn, viewMode === 'grid' && styles.segActive]}
              onPress={() => setViewMode('grid')}
            >
              <Ionicons
                name="grid-outline"
                size={16}
                color={viewMode === 'grid' ? '#fff' : NauraColors.textSecondary}
              />
              <Text
                style={[
                  styles.segText,
                  viewMode === 'grid' && styles.segTextActive,
                ]}
              >
                Kisi
              </Text>
            </TouchableOpacity>
            <TouchableOpacity
              style={[styles.segBtn, viewMode === 'list' && styles.segActive]}
              onPress={() => setViewMode('list')}
            >
              <Ionicons
                name="list-outline"
                size={16}
                color={viewMode === 'list' ? '#fff' : NauraColors.textSecondary}
              />
              <Text
                style={[
                  styles.segText,
                  viewMode === 'list' && styles.segTextActive,
                ]}
              >
                Daftar
              </Text>
            </TouchableOpacity>
          </View>
        </View>
      </View>

      <ScrollView contentContainerStyle={styles.scroll}>
        {viewMode === 'grid' ? (
          <View style={styles.grid}>
            {filtered.map((item) => (
              <TouchableOpacity
                key={item.id}
                style={[styles.gridCard, cardShadow]}
                onPress={() => router.push(`/patungan/${item.id}`)}
              >
                <Image
                  source={getProductImage(item.name)}
                  style={styles.imgBox}
                  resizeMode="cover"
                />
                <Text style={styles.name}>{item.name}</Text>
                <View style={styles.priceCompare}>
                  <View>
                    <Text style={styles.priceLabel}>Normal</Text>
                    <Text style={styles.normalPrice}>
                      {formatRupiah(item.normalPrice)}
                    </Text>
                  </View>
                  <View>
                    <Text style={styles.priceLabel}>Kelompok</Text>
                    <Text style={styles.groupPrice}>
                      {formatRupiah(item.groupPrice)}
                    </Text>
                  </View>
                </View>
                <ProgressBar
                  current={item.collectedQty}
                  target={item.targetQty}
                  height={6}
                />
                <Text style={styles.qtyText}>
                  {item.collectedQty}/{item.targetQty} {item.unit}
                </Text>
              </TouchableOpacity>
            ))}
          </View>
        ) : (
          <View style={{ gap: 12 }}>
            {filtered.map((item) => (
              <TouchableOpacity
                key={item.id}
                style={[styles.listCard, cardShadow]}
                onPress={() => router.push(`/patungan/${item.id}`)}
              >
                <Image
                  source={getProductImage(item.name)}
                  style={styles.listEmoji}
                  resizeMode="cover"
                />
                <View style={{ flex: 1, gap: 4 }}>
                  <Text style={styles.name}>{item.name}</Text>
                  <Text style={styles.groupPrice}>
                    {formatRupiah(item.groupPrice)} / {item.unit}{' '}
                    <Text style={styles.normalPrice}>
                      {formatRupiah(item.normalPrice)}
                    </Text>
                  </Text>
                  <ProgressBar
                    current={item.collectedQty}
                    target={item.targetQty}
                    height={6}
                  />
                </View>
              </TouchableOpacity>
            ))}
          </View>
        )}
      </ScrollView>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe: {
    flex: 1,
    backgroundColor: NauraColors.bgPage,
  },
  header: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 16,
    paddingVertical: 12,
  },
  backBtn: {
    width: 40,
    height: 40,
    borderRadius: 14,
    backgroundColor: NauraColors.surface,
    alignItems: 'center',
    justifyContent: 'center',
  },
  headerTitle: {
    fontSize: 16,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  controls: {
    paddingHorizontal: 16,
    paddingBottom: 12,
    gap: 10,
  },
  searchBox: {
    height: 48,
    borderRadius: NauraRadius.lg,
    backgroundColor: NauraColors.surface,
    flexDirection: 'row',
    alignItems: 'center',
    paddingHorizontal: 14,
    gap: 8,
  },
  searchInput: {
    flex: 1,
    fontSize: 14,
    color: NauraColors.textPrimary,
  },
  toggleRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  segmented: {
    flexDirection: 'row',
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.md,
    padding: 3,
  },
  segBtn: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 5,
    paddingHorizontal: 14,
    paddingVertical: 7,
    borderRadius: NauraRadius.sm,
  },
  segActive: {
    backgroundColor: NauraColors.primary,
  },
  segText: {
    fontSize: 12,
    fontWeight: '700',
    color: NauraColors.textSecondary,
  },
  segTextActive: {
    color: '#fff',
  },
  scroll: {
    paddingHorizontal: 16,
    paddingBottom: 32,
  },
  grid: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 12,
  },
  gridCard: {
    width: '48%',
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.xl,
    padding: 10,
    gap: 6,
  },
  imgBox: {
    width: '100%',
    height: 96,
    borderRadius: 12,
  },
  name: {
    fontSize: 15,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  priceCompare: {
    flexDirection: 'row',
    justifyContent: 'space-between',
  },
  priceLabel: {
    fontSize: 10,
    color: NauraColors.textMuted,
  },
  normalPrice: {
    fontSize: 11,
    color: NauraColors.textMuted,
    textDecorationLine: 'line-through',
  },
  groupPrice: {
    fontSize: 13,
    fontWeight: '700',
    color: NauraColors.primary,
  },
  qtyText: {
    fontSize: 11,
    fontWeight: '600',
    color: NauraColors.textSecondary,
  },
  listCard: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.xl,
    padding: 12,
  },
  listEmoji: {
    width: 58,
    height: 58,
    borderRadius: 12,
  },
});
