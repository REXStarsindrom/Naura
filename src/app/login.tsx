import { LinearGradient } from 'expo-linear-gradient';
import { useRouter } from 'expo-router';
import React, { useState } from 'react';
import {
  KeyboardAvoidingView,
  Platform,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  TouchableOpacity,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import {
  NauraLogomark,
  PrimaryButton,
  cardShadow,
} from '@/components/naura-ui';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';

export default function LoginScreen() {
  const router = useRouter();
  const [phone, setPhone] = useState('812 3456 7890');

  return (
    <LinearGradient
      colors={['#D5EDE0', '#F2F8F4', '#FAFBF9']}
      locations={[0, 0.36, 1]}
      style={{ flex: 1 }}
    >
      <SafeAreaView style={{ flex: 1 }}>
        <KeyboardAvoidingView
          behavior={Platform.OS === 'ios' ? 'padding' : undefined}
          style={{ flex: 1 }}
        >
          <ScrollView
            contentContainerStyle={styles.scroll}
            keyboardShouldPersistTaps="handled"
          >
            <View style={styles.logoWrap}>
              <NauraLogomark size={76} />
              <Text style={styles.brandTitle}>NAURA</Text>
            </View>

            <Text style={styles.title}>Masuk ke akun Ibu</Text>
            <Text style={styles.subtitle}>
              Kami kirim kode verifikasi lewat SMS.
            </Text>

            <View style={styles.fieldGroup}>
              <Text style={styles.label}>Nomor HP</Text>
              <View style={[styles.phoneRow, cardShadow]}>
                <Text style={styles.prefix}>+62</Text>
                <TextInput
                  style={styles.input}
                  value={phone}
                  onChangeText={setPhone}
                  placeholder="812 xxxx xxxx"
                  placeholderTextColor={NauraColors.textMuted}
                  keyboardType="phone-pad"
                />
              </View>
            </View>

            <View style={styles.ctaWrap}>
              <PrimaryButton
                title="Kirim kode verifikasi"
                onPress={() =>
                  router.push({
                    pathname: '/otp',
                    params: { phone: `+62 ${phone}` },
                  })
                }
              />
            </View>

            <TouchableOpacity
              style={styles.linkBtn}
              onPress={() => router.push('/register')}
            >
              <Text style={styles.linkText}>
                Belum punya akun? <Text style={styles.linkBold}>Daftar</Text>
              </Text>
            </TouchableOpacity>

            <Text style={styles.terms}>
              Dengan melanjutkan, Ibu menyetujui ketentuan layanan dan kebijakan
              privasi NAURA.
            </Text>
          </ScrollView>
        </KeyboardAvoidingView>
      </SafeAreaView>
    </LinearGradient>
  );
}

const styles = StyleSheet.create({
  scroll: {
    flexGrow: 1,
    paddingHorizontal: 24,
    paddingTop: 32,
    paddingBottom: 24,
  },
  logoWrap: {
    alignItems: 'center',
    marginBottom: 28,
  },
  brandTitle: {
    marginTop: 6,
    fontSize: 26,
    fontWeight: '900',
    color: NauraColors.primaryDark,
    letterSpacing: 1,
  },
  title: {
    fontSize: 24,
    fontWeight: '800',
    color: NauraColors.textPrimary,
    textAlign: 'center',
  },
  subtitle: {
    fontSize: 13,
    color: NauraColors.textSecondary,
    textAlign: 'center',
    marginTop: 6,
    marginBottom: 32,
  },
  fieldGroup: {
    gap: 8,
  },
  label: {
    fontSize: 13,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  phoneRow: {
    flexDirection: 'row',
    alignItems: 'center',
    height: 54,
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.md,
    paddingHorizontal: 16,
    gap: 12,
  },
  prefix: {
    fontSize: 15,
    fontWeight: '600',
    color: NauraColors.textSecondary,
  },
  input: {
    flex: 1,
    fontSize: 15,
    color: NauraColors.textPrimary,
  },
  ctaWrap: {
    marginTop: 22,
  },
  linkBtn: {
    marginTop: 18,
    alignItems: 'center',
  },
  linkText: {
    fontSize: 13,
    fontWeight: '600',
    color: NauraColors.primary,
  },
  linkBold: {
    color: NauraColors.primaryDark,
    fontWeight: '800',
  },
  terms: {
    marginTop: 'auto',
    paddingTop: 32,
    textAlign: 'center',
    fontSize: 11,
    color: NauraColors.textMuted,
    lineHeight: 16,
  },
});
