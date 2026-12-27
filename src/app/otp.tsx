import { Ionicons } from '@expo/vector-icons';
import { useLocalSearchParams, useRouter } from 'expo-router';
import React, { useState } from 'react';
import {
  StyleSheet,
  Text,
  TextInput,
  TouchableOpacity,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { PrimaryButton } from '@/components/naura-ui';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';
import { useNaura } from '@/context/naura-context';

export default function OtpScreen() {
  const router = useRouter();
  const { phone } = useLocalSearchParams<{ phone?: string }>();
  const { setIsAuthenticated } = useNaura();
  const [otp, setOtp] = useState('482910');

  const handleVerify = () => {
    setIsAuthenticated(true);
    router.replace('/(tabs)');
  };

  return (
    <SafeAreaView style={styles.safe}>
      <View style={styles.mintHeader} />
      <View style={styles.container}>
        <TouchableOpacity style={styles.backBtn} onPress={() => router.back()}>
          <Ionicons name="chevron-back" size={22} color={NauraColors.textPrimary} />
        </TouchableOpacity>

        <Text style={styles.step}>LANGKAH 2 DARI 2</Text>
        <Text style={styles.title}>Verifikasi kode OTP</Text>
        <Text style={styles.subtitle}>
          Masukkan 6 digit kode yang dikirim ke{' '}
          <Text style={{ fontWeight: '700', color: NauraColors.textPrimary }}>
            {phone ?? '+62 812 3456 7890'}
          </Text>
        </Text>

        <View style={styles.otpBoxes}>
          {[0, 1, 2, 3, 4, 5].map((idx) => (
            <View key={idx} style={styles.otpBox}>
              <Text style={styles.otpChar}>{otp[idx] ?? '·'}</Text>
            </View>
          ))}
        </View>

        <TextInput
          style={styles.hiddenInput}
          value={otp}
          onChangeText={(t) => setOtp(t.replace(/\D/g, '').slice(0, 6))}
          keyboardType="number-pad"
          maxLength={6}
          placeholder="Ketik 6 digit OTP (contoh: 482910)"
          placeholderTextColor={NauraColors.textMuted}
        />

        <View style={styles.securityNote}>
          <Ionicons
            name="shield-checkmark"
            size={18}
            color={NauraColors.primary}
          />
          <Text style={styles.securityText}>
            Jangan bagikan kode OTP kepada siapa pun, termasuk pihak yang mengaku
            dari NAURA.
          </Text>
        </View>

        <View style={{ marginTop: 'auto', gap: 12 }}>
          <PrimaryButton
            title="Verifikasi & Masuk"
            onPress={handleVerify}
            disabled={otp.length < 6}
          />
          <TouchableOpacity onPress={() => router.back()} style={styles.changeBtn}>
            <Text style={styles.changeText}>Ubah nomor HP</Text>
          </TouchableOpacity>
        </View>
      </View>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe: {
    flex: 1,
    backgroundColor: NauraColors.bgPage,
  },
  mintHeader: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    height: 150,
    backgroundColor: NauraColors.bgTopMint,
  },
  container: {
    flex: 1,
    padding: 24,
  },
  backBtn: {
    width: 40,
    height: 40,
    borderRadius: 20,
    backgroundColor: NauraColors.surface,
    alignItems: 'center',
    justifyContent: 'center',
    marginBottom: 20,
  },
  step: {
    fontSize: 11,
    fontWeight: '700',
    color: NauraColors.primary,
    letterSpacing: 0.8,
  },
  title: {
    fontSize: 24,
    fontWeight: '800',
    color: NauraColors.textPrimary,
    marginTop: 6,
  },
  subtitle: {
    fontSize: 13,
    color: NauraColors.textSecondary,
    marginTop: 6,
    lineHeight: 19,
  },
  otpBoxes: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    marginTop: 28,
    marginBottom: 14,
  },
  otpBox: {
    width: 48,
    height: 56,
    borderRadius: NauraRadius.md,
    backgroundColor: NauraColors.surface,
    borderWidth: 1.5,
    borderColor: NauraColors.primaryBorder,
    alignItems: 'center',
    justifyContent: 'center',
  },
  otpChar: {
    fontSize: 22,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  hiddenInput: {
    height: 44,
    borderRadius: NauraRadius.sm,
    backgroundColor: NauraColors.surfaceMuted,
    paddingHorizontal: 12,
    fontSize: 13,
    color: NauraColors.textPrimary,
    textAlign: 'center',
  },
  securityNote: {
    marginTop: 20,
    flexDirection: 'row',
    gap: 10,
    padding: 14,
    borderRadius: NauraRadius.md,
    backgroundColor: NauraColors.primarySoft,
    alignItems: 'flex-start',
  },
  securityText: {
    flex: 1,
    fontSize: 12,
    color: NauraColors.primaryDark,
    lineHeight: 18,
  },
  changeBtn: {
    alignItems: 'center',
    paddingVertical: 6,
  },
  changeText: {
    fontSize: 13,
    fontWeight: '600',
    color: NauraColors.primary,
  },
});
