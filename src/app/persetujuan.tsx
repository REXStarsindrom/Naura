import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import React from 'react';
import {
  ScrollView,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { NauraColors, NauraRadius } from '@/constants/naura-theme';
import { useNaura } from '@/context/naura-context';

export default function PersetujuanScreen() {
  const router = useRouter();
  const { approvals, resolveApproval } = useNaura();

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <View style={styles.header}>
        <TouchableOpacity style={styles.backBtn} onPress={() => router.back()}>
          <Ionicons name="chevron-back" size={22} color={NauraColors.textPrimary} />
        </TouchableOpacity>
        <View style={{ flex: 1, marginLeft: 10 }}>
          <Text style={styles.headerTitle}>Gerbang Persetujuan</Text>
          <Text style={styles.headerSub}>AI mengerjakan, warga memutuskan</Text>
        </View>
      </View>

      <ScrollView contentContainerStyle={styles.scroll}>
        <View style={styles.infoBox}>
          <Ionicons
            name="shield-checkmark"
            size={20}
            color={NauraColors.primary}
          />
          <Text style={styles.infoText}>
            Setiap tindakan AI yang berdampak pada pesanan, uang, atau
            pengiriman wajib mendapat persetujuan manusia.
          </Text>
        </View>

        {approvals.map((item) => (
          <View key={item.id} style={styles.card}>
            <View style={styles.rowBetween}>
              <Text style={styles.agentBadge}>{item.agent}</Text>
              <Text style={styles.timeText}>{item.timestamp}</Text>
            </View>
            <Text style={styles.cardTitle}>{item.title}</Text>
            <Text style={styles.cardSub}>{item.summary}</Text>

            {item.impactAmount && (
              <View style={styles.impactBox}>
                <Text style={styles.impactLabel}>Dampak Nominal</Text>
                <Text style={styles.impactVal}>{item.impactAmount}</Text>
              </View>
            )}

            {item.status === 'pending' ? (
              <View style={styles.btnRow}>
                <TouchableOpacity
                  style={styles.rejectBtn}
                  onPress={() => resolveApproval(item.id, 'rejected')}
                >
                  <Text style={styles.rejectText}>Tolak</Text>
                </TouchableOpacity>
                <TouchableOpacity
                  style={styles.approveBtn}
                  onPress={() => resolveApproval(item.id, 'approved')}
                >
                  <Text style={styles.approveText}>Setujui (ACC)</Text>
                </TouchableOpacity>
              </View>
            ) : (
              <View
                style={[
                  styles.statusBanner,
                  item.status === 'approved'
                    ? styles.statusApproved
                    : styles.statusRejected,
                ]}
              >
                <Text style={styles.statusText}>
                  {item.status === 'approved'
                    ? '✓ Disetujui oleh Manusia'
                    : '✕ Ditolak oleh Manusia'}
                </Text>
              </View>
            )}
          </View>
        ))}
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
    paddingHorizontal: 16,
    paddingVertical: 12,
    backgroundColor: NauraColors.bgTopMint,
  },
  backBtn: {
    width: 38,
    height: 38,
    borderRadius: 19,
    backgroundColor: NauraColors.surface,
    alignItems: 'center',
    justifyContent: 'center',
  },
  headerTitle: {
    fontSize: 16,
    fontWeight: '800',
    color: NauraColors.textPrimary,
  },
  headerSub: {
    fontSize: 11,
    color: NauraColors.textSecondary,
  },
  scroll: {
    padding: 16,
    gap: 12,
  },
  infoBox: {
    flexDirection: 'row',
    gap: 10,
    backgroundColor: NauraColors.primarySoft,
    borderRadius: NauraRadius.md,
    padding: 12,
    alignItems: 'flex-start',
  },
  infoText: {
    flex: 1,
    fontSize: 12,
    color: NauraColors.primaryDark,
    lineHeight: 18,
  },
  card: {
    backgroundColor: NauraColors.surface,
    borderRadius: NauraRadius.lg,
    padding: 16,
    borderWidth: 1,
    borderColor: NauraColors.border,
    gap: 8,
  },
  rowBetween: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  agentBadge: {
    fontSize: 11,
    fontWeight: '700',
    color: NauraColors.primary,
    backgroundColor: NauraColors.primarySoft,
    paddingHorizontal: 10,
    paddingVertical: 4,
    borderRadius: NauraRadius.pill,
  },
  timeText: {
    fontSize: 11,
    color: NauraColors.textMuted,
  },
  cardTitle: {
    fontSize: 15,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
  cardSub: {
    fontSize: 13,
    color: NauraColors.textSecondary,
    lineHeight: 18,
  },
  impactBox: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    backgroundColor: NauraColors.surfaceMuted,
    padding: 10,
    borderRadius: NauraRadius.sm,
  },
  impactLabel: {
    fontSize: 12,
    color: NauraColors.textSecondary,
  },
  impactVal: {
    fontSize: 13,
    fontWeight: '800',
    color: NauraColors.primaryDark,
  },
  btnRow: {
    flexDirection: 'row',
    gap: 10,
    marginTop: 4,
  },
  rejectBtn: {
    flex: 1,
    height: 44,
    borderRadius: NauraRadius.md,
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
  approveBtn: {
    flex: 1,
    height: 44,
    borderRadius: NauraRadius.md,
    backgroundColor: NauraColors.primary,
    alignItems: 'center',
    justifyContent: 'center',
  },
  approveText: {
    color: '#fff',
    fontWeight: '700',
    fontSize: 13,
  },
  statusBanner: {
    padding: 10,
    borderRadius: NauraRadius.sm,
    alignItems: 'center',
  },
  statusApproved: {
    backgroundColor: NauraColors.successSoft,
  },
  statusRejected: {
    backgroundColor: NauraColors.dangerSoft,
  },
  statusText: {
    fontSize: 12,
    fontWeight: '700',
    color: NauraColors.textPrimary,
  },
});
