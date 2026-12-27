import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import React, { useState } from 'react';
import {
  Alert,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  TouchableOpacity,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { PrimaryButton } from '@/components/naura-ui';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';

export default function MitraTambahBarangScreen() {
  const router = useRouter();
  const [name, setName] = useState('');
  const [price, setPrice] = useState('');
  const [minQty, setMinQty] = useState('');
  const [area, setArea] = useState('');

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <View style={styles.mintBg} />
      <ScrollView contentContainerStyle={styles.scroll}>
        <TouchableOpacity style={styles.backBtn} onPress={() => router.back()}>
          <Ionicons name="chevron-back" size={22} color={NauraColors.textPrimary} />
        </TouchableOpacity>

        <Text style={styles.title}>Tambah barang grosir</Text>
        <Text style={styles.sub}>
          Barang ini bisa dibuka patungannya oleh warga.
        </Text>

        <TouchableOpacity style={styles.uploadBox}>
          <Ionicons name="camera-outline" size={24} color={NauraColors.primary} />
          <Text style={styles.uploadText}>+ Unggah foto barang</Text>
        </TouchableOpacity>

        <View style={styles.field}>
          <Text style={styles.label}>Nama barang</Text>
          <TextInput
            style={styles.input}
            value={name}
            onChangeText={setName}
            placeholder="Contoh: Beras"
            placeholderTextColor={NauraColors.textMuted}
          />
        </View>

        <View style={styles.field}>
          <Text style={styles.label}>Harga grosir per satuan</Text>
          <TextInput
            style={styles.input}
            value={price}
            onChangeText={setPrice}
            placeholder="Rp 0 / kg"
            placeholderTextColor={NauraColors.textMuted}
            keyboardType="numeric"
          />
        </View>

        <View style={styles.field}>
          <Text style={styles.label}>Minimal patungan</Text>
          <TextInput
            style={styles.input}
            value={minQty}
            onChangeText={setMinQty}
            placeholder="Contoh: 25 kg"
            placeholderTextColor={NauraColors.textMuted}
          />
        </View>

        <View style={styles.field}>
          <Text style={styles.label}>Area pengiriman</Text>
          <TextInput
            style={styles.input}
            value={area}
            onChangeText={setArea}
            placeholder="Pilih RT / RW"
            placeholderTextColor={NauraColors.textMuted}
          />
        </View>

        <View style={{ marginTop: 10 }}>
          <PrimaryButton
            title="Simpan barang"
            onPress={() => {
              Alert.alert('Tersimpan', 'Barang grosir siap masuk katalog.', [
                { text: 'OK', onPress: () => router.back() },
              ]);
            }}
          />
        </View>
      </ScrollView>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe: {
    flex: 1,
    backgroundColor: NauraColors.bgPage,
  },
  mintBg: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    height: 150,
    backgroundColor: NauraColors.bgTopMint,
  },
  scroll: {
    padding: 20,
    gap: 14,
  },
  backBtn: {
    width: 40,
    height: 40,
    borderRadius: 20,
    backgroundColor: NauraColors.surface,
    alignItems: 'center',
    justifyContent: 'center',
  },
  title: {
    fontSize: 24,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
  sub: {
    fontSize: 13,
    color: NauraColors.textSecondary,
    marginTop: -8,
  },
  uploadBox: {
    height: 112,
    borderRadius: NauraRadius.lg,
    borderWidth: 1.5,
    borderStyle: 'dashed',
    borderColor: NauraColors.primary,
    backgroundColor: NauraColors.primarySoft,
    alignItems: 'center',
    justifyContent: 'center',
    gap: 6,
  },
  uploadText: {
    fontSize: 13,
    fontWeight: '700',
    color: NauraColors.primary,
  },
  field: {
    gap: 6,
  },
  label: {
    fontSize: 13,
    fontWeight: '600',
    color: NauraColors.textPrimary,
  },
  input: {
    height: 50,
    borderRadius: NauraRadius.md,
    backgroundColor: NauraColors.surface,
    borderWidth: 1,
    borderColor: NauraColors.borderStrong,
    paddingHorizontal: 14,
    fontSize: 14,
    color: NauraColors.textPrimary,
  },
});
