import { Ionicons } from '@expo/vector-icons';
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

import { NauraColors, NauraRadius } from '@/constants/naura-theme';

type AgentType = 'belanja' | 'operasional' | 'penjual';

const AGENT_INFO: Record<
  AgentType,
  { name: string; sampleReply: string; promptChip: string }
> = {
  belanja: {
    name: 'Agen Belanja',
    promptChip: 'Cari patungan beras 2 kg di RT 05',
    sampleReply:
      'Saya menemukan patungan Beras di RT 05 (Penggilingan Sri Rejeki, Rp13.000/kg, terkumpul 15/25 kg). Estimasi porsi 2 kg = Rp26.000. Silakan setujui di Gerbang Persetujuan.',
  },
  operasional: {
    name: 'Agen Operasional',
    promptChip: 'Hitung pembagian porsi & rekomendasi kurir RT 03',
    sampleReply:
      'Patungan Beras RT 03 sudah memenuhi kuota 25/25 kg (total Rp325.000). Rekomendasi kurir terdekat: Pak Budi (Mitra Antar). Menunggu persetujuan penutupan.',
  },
  penjual: {
    name: 'Agen Penjual',
    promptChip: 'Analisis stok & rekomendasi harga telur minggu ini',
    sampleReply:
      'Permintaan Telur di RT 05 meningkat. Harga patungan disarankan Rp27.500/kg (lebih hemat Rp3.500 dari harga normal) dengan target 15 kg.',
  },
};

export default function ChatAIScreen() {
  const router = useRouter();
  const [agent, setAgent] = useState<AgentType>('belanja');
  const [input, setInput] = useState('');
  const [messages, setMessages] = useState<
    { sender: 'user' | 'ai'; text: string }[]
  >([
    {
      sender: 'ai',
      text: 'Halo! Saya AI NAURA. Prinsip kami: AI mengerjakan, warga memutuskan. Ada kebutuhan belanja atau operasional yang ingin dibantu?',
    },
  ]);

  const sendMessage = (textToSend?: string) => {
    const content = (textToSend ?? input).trim();
    if (!content) return;
    const reply = AGENT_INFO[agent].sampleReply;
    setMessages((prev) => [
      ...prev,
      { sender: 'user', text: content },
      { sender: 'ai', text: reply },
    ]);
    if (!textToSend) setInput('');
  };

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <View style={styles.header}>
        <TouchableOpacity style={styles.backBtn} onPress={() => router.back()}>
          <Ionicons name="chevron-back" size={22} color={NauraColors.textPrimary} />
        </TouchableOpacity>
        <View style={{ flex: 1, marginLeft: 10 }}>
          <Text style={styles.headerTitle}>Asisten AI NAURA</Text>
          <Text style={styles.headerSub}>AI mengerjakan, warga memutuskan</Text>
        </View>
        <TouchableOpacity
          style={styles.gateChip}
          onPress={() => router.push('/persetujuan')}
        >
          <Text style={styles.gateChipText}>Persetujuan</Text>
        </TouchableOpacity>
      </View>

      <View style={styles.agentTabs}>
        {(['belanja', 'operasional', 'penjual'] as AgentType[]).map((key) => {
          const active = agent === key;
          return (
            <TouchableOpacity
              key={key}
              style={[styles.agentTab, active && styles.agentTabActive]}
              onPress={() => setAgent(key)}
            >
              <Text
                style={[
                  styles.agentTabText,
                  active && styles.agentTabTextActive,
                ]}
              >
                {AGENT_INFO[key].name}
              </Text>
            </TouchableOpacity>
          );
        })}
      </View>

      <KeyboardAvoidingView
        behavior={Platform.OS === 'ios' ? 'padding' : undefined}
        style={{ flex: 1 }}
      >
        <ScrollView contentContainerStyle={styles.chatList}>
          {messages.map((m, idx) => (
            <View
              key={idx}
              style={[
                styles.bubble,
                m.sender === 'user' ? styles.userBubble : styles.aiBubble,
              ]}
            >
              <Text
                style={[
                  styles.bubbleText,
                  m.sender === 'user' && { color: '#fff' },
                ]}
              >
                {m.text}
              </Text>
            </View>
          ))}

          <TouchableOpacity
            style={styles.promptChip}
            onPress={() => sendMessage(AGENT_INFO[agent].promptChip)}
          >
            <Ionicons name="sparkles" size={14} color={NauraColors.primary} />
            <Text style={styles.promptChipText}>
              Coba: “{AGENT_INFO[agent].promptChip}”
            </Text>
          </TouchableOpacity>
        </ScrollView>

        <View style={styles.inputBar}>
          <TextInput
            style={styles.textInput}
            value={input}
            onChangeText={setInput}
            placeholder={`Tanya ${AGENT_INFO[agent].name}...`}
            placeholderTextColor={NauraColors.textMuted}
          />
          <TouchableOpacity
            style={styles.sendBtn}
            onPress={() => sendMessage()}
          >
            <Ionicons name="send" size={18} color="#fff" />
          </TouchableOpacity>
        </View>
      </KeyboardAvoidingView>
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
  gateChip: {
    backgroundColor: NauraColors.primary,
    paddingHorizontal: 10,
    paddingVertical: 6,
    borderRadius: NauraRadius.pill,
  },
  gateChipText: {
    color: '#fff',
    fontSize: 11,
    fontWeight: '700',
  },
  agentTabs: {
    flexDirection: 'row',
    paddingHorizontal: 16,
    paddingVertical: 10,
    gap: 8,
    backgroundColor: NauraColors.surface,
    borderBottomWidth: 1,
    borderBottomColor: NauraColors.border,
  },
  agentTab: {
    flex: 1,
    paddingVertical: 8,
    borderRadius: NauraRadius.pill,
    backgroundColor: NauraColors.surfaceMuted,
    alignItems: 'center',
  },
  agentTabActive: {
    backgroundColor: NauraColors.primarySoft,
    borderWidth: 1,
    borderColor: NauraColors.primary,
  },
  agentTabText: {
    fontSize: 11,
    fontWeight: '700',
    color: NauraColors.textSecondary,
  },
  agentTabTextActive: {
    color: NauraColors.primaryDark,
  },
  chatList: {
    padding: 16,
    gap: 10,
  },
  bubble: {
    maxWidth: '85%',
    padding: 14,
    borderRadius: NauraRadius.lg,
  },
  aiBubble: {
    alignSelf: 'flex-start',
    backgroundColor: NauraColors.surface,
    borderWidth: 1,
    borderColor: NauraColors.border,
  },
  userBubble: {
    alignSelf: 'flex-end',
    backgroundColor: NauraColors.primary,
  },
  bubbleText: {
    fontSize: 13,
    lineHeight: 19,
    color: NauraColors.textPrimary,
  },
  promptChip: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    alignSelf: 'flex-start',
    backgroundColor: NauraColors.primarySoft,
    paddingHorizontal: 12,
    paddingVertical: 8,
    borderRadius: NauraRadius.pill,
    marginTop: 6,
  },
  promptChipText: {
    fontSize: 12,
    fontWeight: '600',
    color: NauraColors.primaryDark,
  },
  inputBar: {
    flexDirection: 'row',
    alignItems: 'center',
    padding: 12,
    gap: 10,
    backgroundColor: NauraColors.surface,
    borderTopWidth: 1,
    borderTopColor: NauraColors.border,
  },
  textInput: {
    flex: 1,
    height: 44,
    borderRadius: NauraRadius.pill,
    backgroundColor: NauraColors.surfaceMuted,
    paddingHorizontal: 16,
    fontSize: 14,
    color: NauraColors.textPrimary,
  },
  sendBtn: {
    width: 44,
    height: 44,
    borderRadius: 22,
    backgroundColor: NauraColors.primary,
    alignItems: 'center',
    justifyContent: 'center',
  },
});
