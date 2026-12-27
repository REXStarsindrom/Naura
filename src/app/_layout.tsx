import { Stack } from 'expo-router';
import * as SplashScreen from 'expo-splash-screen';
import { StatusBar } from 'expo-status-bar';
import React, { useEffect } from 'react';
import { SafeAreaProvider } from 'react-native-safe-area-context';

import { NauraColors } from '@/constants/naura-theme';
import { NauraProvider } from '@/context/naura-context';

SplashScreen.preventAutoHideAsync();

export default function RootLayout() {
  useEffect(() => {
    SplashScreen.hideAsync();
  }, []);

  return (
    <SafeAreaProvider>
      <NauraProvider>
        <StatusBar style="dark" />
        <Stack screenOptions={{ headerShown: false }}>
          <Stack.Screen name="index" />
          <Stack.Screen name="login" />
          <Stack.Screen name="otp" />
          <Stack.Screen name="register" />
          <Stack.Screen name="(tabs)" />
          <Stack.Screen name="katalog" />
          <Stack.Screen name="patungan/[id]" />
          <Stack.Screen name="mitra-tambah-barang" />
          <Stack.Screen name="mitra-antar-detail" />
          <Stack.Screen name="chat-ai" />
          <Stack.Screen name="persetujuan" />
        </Stack>
      </NauraProvider>
    </SafeAreaProvider>
  );
}
