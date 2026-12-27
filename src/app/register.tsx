import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import React, { useState } from 'react';
import {
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  TouchableOpacity,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { NauraLogomark, PrimaryButton } from '@/components/naura-ui';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';
import { useNaura } from '@/context/naura-context';

const RT_OPTIONS = ['RT 04 / RW 03', 'RT 05 / RW 03', 'RT 06 / RW 03'];

export default function RegisterScreen() {
  const router = useRouter();
  const { setIsAuthenticated } = useNaura();
  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  const [selectedRt, setSelectedRt] = useState('RT 05 / RW 03');
  const [address, setAddress] = useState('');
  const [notifyNew, setNotifyNew] = useState(true);

  const handleRegister = () => {
    setIsAuthenticated(true);
    router.replace('/(tabs)');
  };

  return (
    <SafeAreaView style={styles.safe}>
      <View style={styles.mintHeader} />
      <ScrollView contentContainerStyle={styles.scroll}>
        <View style={styles.headerRow}>
          <NauraLogomark size={36} />
          <Text style={styles.brand}>NAURA</Text>
        </View>

        <Text style={styles.title}>Daftar akun baru</Text>
        <Text style={styles.subtitle}>
          Isi data singkat untuk ikut patungan di RT Ibu.
        </Text>

        <View style={styles.form}>
          <View style={styles.field}>
            <Text style={styles.label}>Nama panggilan</Text>
            <TextInput
              style={styles.input}
              value={name}
              onChangeText={setName}
              placeholder="Contoh: Bu Rismay"
              placeholderTextColor={NauraColors.textMuted}
            />
          </View>

          <View style={styles.field}>
            <Text style={styles.label}>Nomor HP</Text>
            <TextInput
              style={styles.input}
              value={phone}
              onChangeText={setPhone}
              placeholder="+62 812 xxxx xxxx"
              placeholderTextColor={NauraColors.textMuted}
              keyboardType="phone-pad"
            />
          </View>

          <View style={styles.field}>
            <Text style={styles.label}>Lingkungan (RT / RW)</Text>
            <View style={styles.rtRow}>
              {RT_OPTIONS.map((rt) => {
                const active = selectedRt === rt;
                return (
                  <TouchableOpacity
                    key={rt}
                    style={[styles.rtChip, active && styles.rtChipActive]}
                    onPress={() => setSelectedRt(rt)}
                  >
                    <Text
                      style={[
                        styles.rtChipText,
                        active && styles.rtChipTextActive,
                      ]}
                    >
                      {rt.split(' ')[0]} {rt.split(' ')[1]}
                    </Text>
                  </TouchableOpacity>
                );
              })}
            </View>
          </View>

          <View style={styles.field}>
            <Text style={styles.label}>Alamat rumah (boleh dikosongkan)</Text>
            <TextInput
              style={styles.input}
              value={address}
              onChangeText={setAddress}
              placeholder="Nama jalan dan nomor rumah"
              placeholderTextColor={NauraColors.textMuted}
            />
          </View>

          <TouchableOpacity
            style={styles.checkboxRow}
            onPress={() => setNotifyNew(!notifyNew)}
          >
            <View style={[styles.checkbox, notifyNew && styles.checkboxChecked]}>
              {notifyNew && <Ionicons name="checkmark" size={14} color="#fff" />}
            </View>
            <Text style={styles.checkboxLabel}>
              Kabari saya jika ada patungan baru
            </Text>
          </TouchableOpacity>
        </View>

        <View style={{ marginTop: 22 }}>
          <PrimaryButton title="Daftar" onPress={handleRegister} />
        </View>

        <TouchableOpacity
          style={styles.linkBtn}
          onPress={() => router.replace('/login')}
        >
          <Text style={styles.linkText}>
            Sudah punya akun? <Text style={styles.linkBold}>Masuk</Text>
          </Text>
        </TouchableOpacity>
      </ScrollView>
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
  scroll: {
    flexGrow: 1,
    paddingHorizontal: 24,
    paddingTop: 18,
    paddingBottom: 28,
  },
  headerRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
    marginBottom: 16,
  },
  brand: {
    fontSize: 16,
    fontWeight: '800',
    color: NauraColors.primaryDark,
  },
  title: {
    fontSize: 24,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
  subtitle: {
    fontSize: 13,
    color: NauraColors.textSecondary,
    marginTop: 4,
    marginBottom: 20,
  },
  form: {
    gap: 14,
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
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.md,
    borderWidth: 1,
    borderColor: NauraColors.borderStrong,
    paddingHorizontal: 14,
    fontSize: 14,
    color: NauraColors.textPrimary,
  },
  rtRow: {
    flexDirection: 'row',
    gap: 8,
  },
  rtChip: {
    flex: 1,
    height: 44,
    borderRadius: NauraRadius.md,
    borderWidth: 1,
    borderColor: NauraColors.borderStrong,
    backgroundColor: NauraColors.surface,
    alignItems: 'center',
    justifyContent: 'center',
  },
  rtChipActive: {
    borderColor: NauraColors.primary,
    backgroundColor: NauraColors.primarySoft,
  },
  rtChipText: {
    fontSize: 13,
    fontWeight: '600',
    color: NauraColors.textSecondary,
  },
  rtChipTextActive: {
    color: NauraColors.primaryDark,
    fontWeight: '700',
  },
  checkboxRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    marginTop: 4,
  },
  checkbox: {
    width: 22,
    height: 22,
    borderRadius: 6,
    borderWidth: 1.5,
    borderColor: NauraColors.primary,
    alignItems: 'center',
    justifyContent: 'center',
    backgroundColor: NauraColors.surface,
  },
  checkboxChecked: {
    backgroundColor: NauraColors.primary,
  },
  checkboxLabel: {
    fontSize: 13,
    color: NauraColors.textPrimary,
  },
  linkBtn: {
    marginTop: 16,
    alignItems: 'center',
  },
  linkText: {
    fontSize: 13,
    color: NauraColors.textSecondary,
  },
  linkBold: {
    color: NauraColors.primary,
    fontWeight: '700',
  },
});
