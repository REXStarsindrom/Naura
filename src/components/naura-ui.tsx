import { Ionicons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import { useRouter } from 'expo-router';
import React, { useState } from 'react';
import {
  Image,
  Modal,
  Pressable,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from 'react-native';

import { NauraImages } from '@/constants/naura-images';
import { NauraColors, NauraRadius } from '@/constants/naura-theme';
import { UserRole, useNaura } from '@/context/naura-context';

export const cardShadow = {
  shadowColor: '#0D4A35',
  shadowOffset: { width: 0, height: 4 },
  shadowOpacity: 0.06,
  shadowRadius: 12,
  elevation: 3,
} as const;

export function NauraMintGradient({ height = 220 }: { height?: number }) {
  return (
    <LinearGradient
      colors={['#D4ECDD', '#E6F4EC', '#F8FAF8']}
      locations={[0, 0.55, 1]}
      style={{
        position: 'absolute',
        top: 0,
        left: 0,
        right: 0,
        height,
      }}
    />
  );
}

export function NauraLogomark({ size = 34 }: { size?: number }) {
  return (
    <Image
      source={NauraImages.emblem}
      style={{ width: size, height: size }}
      resizeMode="contain"
    />
  );
}

const ROLE_META: Record<
  UserRole,
  { label: string; subtitle: string; initials: string; desc: string }
> = {
  warga: {
    label: 'Warga',
    subtitle: 'RT 05',
    initials: 'R',
    desc: 'Belanja kelompok, ikut patungan, lacak pesanan',
  },
  mitra_antar: {
    label: 'Mitra Antar',
    subtitle: 'Mitra Antar',
    initials: 'M',
    desc: 'Tugas antar, rute pengiriman, bukti foto, setoran COD',
  },
  penjual: {
    label: 'Penjual / Pemasok',
    subtitle: 'Mitra',
    initials: 'SR',
    desc: 'Pesanan patungan masuk, katalog sembako, tambah barang',
  },
  admin: {
    label: 'Admin RT',
    subtitle: 'Admin',
    initials: 'A',
    desc: 'Pengawasan RT, persetujuan AI, audit aktivitas',
  },
};

export function NauraTopBar({
  subtitleOverride,
}: {
  subtitleOverride?: string;
}) {
  const { role, setRole } = useNaura();
  const [modalVisible, setModalVisible] = useState(false);
  const meta = ROLE_META[role];

  return (
    <>
      <View style={styles.topBar}>
        <View style={styles.topBarLeft}>
          <NauraLogomark size={30} />
          <Text style={styles.brandText}>
            NAURA{' '}
            <Text style={styles.brandSubText}>
              · {subtitleOverride ?? meta.subtitle}
            </Text>
          </Text>
        </View>

        <TouchableOpacity
          style={styles.avatarBtn}
          onPress={() => setModalVisible(true)}
          accessibilityLabel="Ganti peran"
        >
          <Text style={styles.avatarText}>{meta.initials}</Text>
        </TouchableOpacity>
      </View>

      <Modal
        visible={modalVisible}
        transparent
        animationType="fade"
        onRequestClose={() => setModalVisible(false)}
      >
        <Pressable
          style={styles.modalBackdrop}
          onPress={() => setModalVisible(false)}
        >
          <Pressable style={styles.modalCard} onPress={() => {}}>
            <Text style={styles.modalTitle}>Ganti Peran Tampilan</Text>
            <Text style={styles.modalSubtitle}>
              Pratinjau 4 dashboard peran NAURA (Phase 2)
            </Text>

            {(Object.keys(ROLE_META) as UserRole[]).map((key) => {
              const item = ROLE_META[key];
              const active = role === key;
              return (
                <TouchableOpacity
                  key={key}
                  style={[styles.roleOption, active && styles.roleOptionActive]}
                  onPress={() => {
                    setRole(key);
                    setModalVisible(false);
                  }}
                >
                  <View style={styles.roleAvatar}>
                    <Text style={styles.roleAvatarText}>{item.initials}</Text>
                  </View>
                  <View style={styles.roleInfo}>
                    <Text style={styles.roleLabel}>{item.label}</Text>
                    <Text style={styles.roleDesc}>{item.desc}</Text>
                  </View>
                  {active && (
                    <Ionicons
                      name="checkmark-circle"
                      size={22}
                      color={NauraColors.primary}
                    />
                  )}
                </TouchableOpacity>
              );
            })}
          </Pressable>
        </Pressable>
      </Modal>
    </>
  );
}

export function PrimaryButton({
  title,
  onPress,
  disabled,
  icon,
}: {
  title: string;
  onPress: () => void;
  disabled?: boolean;
  icon?: keyof typeof Ionicons.glyphMap;
}) {
  return (
    <TouchableOpacity
      style={[styles.primaryBtn, disabled && styles.primaryBtnDisabled]}
      onPress={onPress}
      disabled={disabled}
      activeOpacity={0.85}
    >
      {icon && (
        <Ionicons
          name={icon}
          size={18}
          color={NauraColors.textOnPrimary}
          style={{ marginRight: 8 }}
        />
      )}
      <Text style={styles.primaryBtnText}>{title}</Text>
    </TouchableOpacity>
  );
}

export function OutlineButton({
  title,
  onPress,
  danger,
}: {
  title: string;
  onPress: () => void;
  danger?: boolean;
}) {
  return (
    <TouchableOpacity
      style={[styles.outlineBtn, danger && styles.outlineBtnDanger]}
      onPress={onPress}
      activeOpacity={0.8}
    >
      <Text
        style={[styles.outlineBtnText, danger && styles.outlineBtnTextDanger]}
      >
        {title}
      </Text>
    </TouchableOpacity>
  );
}

export function ProgressBar({
  current,
  target,
  height = 6,
}: {
  current: number;
  target: number;
  height?: number;
}) {
  const pct = target > 0 ? Math.min(100, Math.round((current / target) * 100)) : 0;
  return (
    <View style={[styles.progressTrack, { height }]}>
      <View style={[styles.progressFill, { width: `${pct}%`, height }]} />
    </View>
  );
}

export function StatBox({
  value,
  label,
}: {
  value: string | number;
  label: string;
}) {
  return (
    <View style={[styles.statBox, cardShadow]}>
      <Text style={styles.statValue}>{value}</Text>
      <Text style={styles.statLabel}>{label}</Text>
    </View>
  );
}

export function FloatingAIButton() {
  const router = useRouter();
  return (
    <TouchableOpacity
      style={styles.fabAI}
      onPress={() => router.push('/chat-ai')}
      activeOpacity={0.88}
    >
      <Ionicons name="sparkles" size={16} color={NauraColors.textOnPrimary} />
      <Text style={styles.fabAIText}>AI</Text>
    </TouchableOpacity>
  );
}

export function formatRupiah(amount: number): string {
  return 'Rp' + amount.toLocaleString('id-ID');
}

const styles = StyleSheet.create({
  topBar: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 20,
    paddingTop: 10,
    paddingBottom: 8,
  },
  topBarLeft: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
  },
  brandText: {
    fontSize: 14,
    fontWeight: '800',
    color: NauraColors.primaryDark,
  },
  brandSubText: {
    fontWeight: '700',
    color: NauraColors.primary,
  },
  avatarBtn: {
    width: 38,
    height: 38,
    borderRadius: 19,
    backgroundColor: NauraColors.primary,
    alignItems: 'center',
    justifyContent: 'center',
  },
  avatarText: {
    color: NauraColors.textOnPrimary,
    fontWeight: '700',
    fontSize: 14,
  },
  modalBackdrop: {
    flex: 1,
    backgroundColor: 'rgba(18, 35, 28, 0.45)',
    justifyContent: 'center',
    padding: 20,
  },
  modalCard: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.xl,
    padding: 20,
    gap: 10,
  },
  modalTitle: {
    fontSize: 18,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  modalSubtitle: {
    fontSize: 13,
    color: NauraColors.textSecondary,
    marginBottom: 4,
  },
  roleOption: {
    flexDirection: 'row',
    alignItems: 'center',
    padding: 12,
    borderRadius: NauraRadius.md,
    borderWidth: 1,
    borderColor: NauraColors.border,
    gap: 12,
  },
  roleOptionActive: {
    borderColor: NauraColors.primary,
    backgroundColor: NauraColors.primarySoft,
  },
  roleAvatar: {
    width: 36,
    height: 36,
    borderRadius: 18,
    backgroundColor: NauraColors.primary,
    alignItems: 'center',
    justifyContent: 'center',
  },
  roleAvatarText: {
    color: '#fff',
    fontWeight: '700',
    fontSize: 13,
  },
  roleInfo: {
    flex: 1,
  },
  roleLabel: {
    fontSize: 15,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  roleDesc: {
    fontSize: 12,
    color: NauraColors.textSecondary,
  },
  primaryBtn: {
    height: 52,
    borderRadius: NauraRadius.md,
    backgroundColor: NauraColors.primary,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    paddingHorizontal: 16,
  },
  primaryBtnDisabled: {
    backgroundColor: '#D6DFDA',
  },
  primaryBtnText: {
    color: NauraColors.textOnPrimary,
    fontSize: 15,
    fontWeight: '700',
  },
  outlineBtn: {
    height: 48,
    borderRadius: NauraRadius.md,
    borderWidth: 1,
    borderColor: NauraColors.primaryBorder,
    backgroundColor: NauraColors.surface,
    alignItems: 'center',
    justifyContent: 'center',
    paddingHorizontal: 16,
  },
  outlineBtnDanger: {
    borderColor: '#F1B8B8',
    backgroundColor: NauraColors.surface,
  },
  outlineBtnText: {
    color: NauraColors.primary,
    fontSize: 14,
    fontWeight: '700',
  },
  outlineBtnTextDanger: {
    color: NauraColors.danger,
  },
  progressTrack: {
    width: '100%',
    backgroundColor: '#E5EDE8',
    borderRadius: 99,
    overflow: 'hidden',
  },
  progressFill: {
    backgroundColor: NauraColors.primary,
    borderRadius: 99,
  },
  statBox: {
    flex: 1,
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.lg,
    padding: 12,
  },
  statValue: {
    fontSize: 22,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  statLabel: {
    fontSize: 12,
    color: NauraColors.textSecondary,
    marginTop: 2,
  },
  fabAI: {
    position: 'absolute',
    right: 20,
    bottom: 20,
    backgroundColor: NauraColors.primaryDark,
    borderRadius: NauraRadius.pill,
    paddingHorizontal: 14,
    paddingVertical: 10,
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    elevation: 4,
    shadowColor: '#000',
    shadowOpacity: 0.18,
    shadowRadius: 6,
    shadowOffset: { width: 0, height: 3 },
  },
  fabAIText: {
    color: NauraColors.textOnPrimary,
    fontWeight: '800',
    fontSize: 13,
  },
});
