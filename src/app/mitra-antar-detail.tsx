import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import React, { useState } from 'react';
import {
  Alert,
  ScrollView,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { PrimaryButton } from '@/components/naura-ui';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';

export default function MitraAntarDetailScreen() {
  const router = useRouter();
  const [step, setStep] = useState<'detail' | 'rute' | 'bukti'>('detail');
  const [photoTaken, setPhotoTaken] = useState(false);

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <View style={styles.mintBg} />
      <ScrollView contentContainerStyle={styles.scroll}>
        <TouchableOpacity
          style={styles.backBtn}
          onPress={() => {
            if (step === 'bukti') setStep('rute');
            else if (step === 'rute') setStep('detail');
            else router.back();
          }}
        >
          <Ionicons name="chevron-back" size={22} color={NauraColors.textPrimary} />
        </TouchableOpacity>

        {step === 'detail' && (
          <>
            <Text style={styles.title}>Detail tugas</Text>
            <Text style={styles.sub}>Nomor pesanan: CONTOH-001 · Urutan 1</Text>

            <View style={styles.card}>
              <Text style={styles.label}>Penerima</Text>
              <Text style={styles.cardTitle}>Bu Rismay</Text>
              <Text style={styles.sub}>
                Jl. Melati No. 12, RT 05 · Estimasi: 10 menit
              </Text>
            </View>

            <View style={styles.card}>
              <Text style={styles.label}>Barang</Text>
              <View style={styles.rowBetween}>
                <Text style={styles.cardTitle}>Beras</Text>
                <Text style={styles.qty}>5 kg</Text>
              </View>
            </View>

            <View style={styles.card}>
              <Text style={styles.label}>Catatan penerima</Text>
              <Text style={styles.sub}>
                Titip ke tetangga sebelah jika tidak ada di rumah.
              </Text>
            </View>

            <View style={styles.amberCard}>
              <Text style={styles.amberText}>
                COD · Tagih ke penerima: Rp65.000
              </Text>
            </View>

            <PrimaryButton title="Berangkat" onPress={() => setStep('rute')} />
          </>
        )}

        {step === 'rute' && (
          <>
            <Text style={styles.title}>Menuju Bu Rismay</Text>
            <Text style={styles.sub}>Rute saran AI, urutan bisa Anda ubah</Text>

            <View style={styles.mapBox}>
              <Ionicons name="navigate" size={40} color={NauraColors.primary} />
              <Text style={styles.mapLabel}>Peta Rute Pengantaran RT 05</Text>
            </View>

            <View style={styles.card}>
              <Text style={styles.cardTitle}>
                Estimasi waktu: 8 menit · Jarak: 1,1 km
              </Text>
              <Text style={styles.sub}>Urutan antar:</Text>
              <Text style={styles.sub}>1. Bu Rismay (Aktif)</Text>
              <Text style={styles.sub}>2. Bu Sari</Text>
            </View>

            <PrimaryButton title="Sudah sampai" onPress={() => setStep('bukti')} />
          </>
        )}

        {step === 'bukti' && (
          <>
            <Text style={styles.title}>Foto bukti antar</Text>
            <Text style={styles.sub}>Pastikan barang terlihat jelas.</Text>

            <TouchableOpacity
              style={styles.photoBox}
              onPress={() => setPhotoTaken(true)}
            >
              <Ionicons
                name={photoTaken ? 'checkmark-circle' : 'camera-outline'}
                size={40}
                color={NauraColors.primary}
              />
              <Text style={styles.photoText}>
                {photoTaken
                  ? 'Foto bukti antar siap dikirim'
                  : 'Belum ada foto (Ketuk untuk ambil foto)'}
              </Text>
            </TouchableOpacity>

            <View style={styles.card}>
              <Text style={styles.cardTitle}>Bu Rismay · CONTOH-001</Text>
              <Text style={styles.sub}>Beras 5 kg</Text>
            </View>

            <PrimaryButton
              title="Ambil foto"
              onPress={() => setPhotoTaken(true)}
            />
            <PrimaryButton
              title="Selesai"
              disabled={!photoTaken}
              onPress={() => {
                Alert.alert('Antaran Selesai', 'Bukti foto antar tersimpan.', [
                  { text: 'OK', onPress: () => router.back() },
                ]);
              }}
            />
          </>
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
    gap: 12,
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
  },
  card: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.lg,
    padding: 16,
    borderWidth: 1,
    borderColor: NauraColors.border,
    gap: 4,
  },
  label: {
    fontSize: 11,
    fontWeight: '600',
    color: NauraColors.textMuted,
  },
  cardTitle: {
    fontSize: 15,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  rowBetween: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  qty: {
    fontSize: 16,
    fontWeight: '800',
    color: NauraColors.primary,
  },
  amberCard: {
    backgroundColor: NauraColors.accentOrangeSoft,
    borderRadius: NauraRadius.lg,
    padding: 14,
    borderWidth: 1,
    borderColor: NauraColors.accentOrangeBorder,
  },
  amberText: {
    fontSize: 13,
    fontWeight: '700',
    color: NauraColors.accentOrange,
  },
  mapBox: {
    height: 200,
    borderRadius: NauraRadius.lg,
    backgroundColor: NauraColors.primarySoft,
    borderWidth: 1,
    borderColor: NauraColors.primaryBorder,
    alignItems: 'center',
    justifyContent: 'center',
    gap: 8,
  },
  mapLabel: {
    fontSize: 13,
    fontWeight: '700',
    color: NauraColors.primaryDark,
  },
  photoBox: {
    height: 210,
    borderRadius: NauraRadius.lg,
    borderWidth: 1.5,
    borderStyle: 'dashed',
    borderColor: NauraColors.primary,
    backgroundColor: NauraColors.primarySoft,
    alignItems: 'center',
    justifyContent: 'center',
    gap: 8,
    paddingHorizontal: 20,
  },
  photoText: {
    fontSize: 13,
    fontWeight: '600',
    color: NauraColors.primaryDark,
    textAlign: 'center',
  },
});
