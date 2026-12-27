import { LinearGradient } from 'expo-linear-gradient';
import { useRouter } from 'expo-router';
import React, { useEffect, useRef } from 'react';
import { Animated, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { NauraLogomark } from '@/components/naura-ui';
import { NauraColors } from '@/constants/naura-theme';
import { useNaura } from '@/context/naura-context';

export default function LoadingScreen() {
  const router = useRouter();
  const { isAuthenticated } = useNaura();
  const progress = useRef(new Animated.Value(0.2)).current;

  useEffect(() => {
    Animated.timing(progress, {
      toValue: 1,
      duration: 1200,
      useNativeDriver: false,
    }).start(() => {
      if (isAuthenticated) {
        router.replace('/(tabs)');
      } else {
        router.replace('/login');
      }
    });
  }, [isAuthenticated, progress, router]);

  const widthInterpolated = progress.interpolate({
    inputRange: [0, 1],
    outputRange: ['15%', '100%'],
  });

  return (
    <LinearGradient
      colors={['#D4ECDD', '#F6F8F2', '#FBEFD9']}
      locations={[0, 0.52, 1]}
      style={{ flex: 1 }}
    >
      <SafeAreaView style={styles.container}>
        <View style={styles.center}>
          <View style={styles.halo}>
            <NauraLogomark size={110} />
          </View>
          <Text style={styles.brand}>NAURA</Text>
          <Text style={styles.tagline}>Patungan Sembako</Text>
          <Text style={styles.subTagline}>
            Belanja bareng tetangga, lebih hemat.
          </Text>
        </View>

        <View style={styles.footer}>
          <View style={styles.track}>
            <Animated.View style={[styles.fill, { width: widthInterpolated }]} />
          </View>
          <Text style={styles.loadingText}>Menyiapkan patungan RT Ibu...</Text>
        </View>
      </SafeAreaView>
    </LinearGradient>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    justifyContent: 'space-between',
    paddingHorizontal: 24,
    paddingVertical: 40,
  },
  center: {
    flex: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  halo: {
    width: 156,
    height: 156,
    borderRadius: 78,
    backgroundColor: 'rgba(255,255,255,0.88)',
    alignItems: 'center',
    justifyContent: 'center',
    marginBottom: 20,
    shadowColor: '#0D4A35',
    shadowOffset: { width: 0, height: 8 },
    shadowOpacity: 0.06,
    shadowRadius: 16,
    elevation: 3,
  },
  brand: {
    fontSize: 42,
    fontWeight: '900',
    letterSpacing: 1.5,
    color: NauraColors.primaryDark,
  },
  tagline: {
    fontSize: 17,
    fontWeight: '700',
    color: NauraColors.textPrimary,
    marginTop: 6,
  },
  subTagline: {
    fontSize: 13,
    color: NauraColors.textSecondary,
    marginTop: 4,
  },
  footer: {
    alignItems: 'center',
    gap: 10,
  },
  track: {
    width: 180,
    height: 6,
    borderRadius: 99,
    backgroundColor: '#E5DEC9',
    overflow: 'hidden',
  },
  fill: {
    height: 6,
    borderRadius: 99,
    backgroundColor: NauraColors.primary,
  },
  loadingText: {
    fontSize: 12,
    color: NauraColors.textSecondary,
  },
});
