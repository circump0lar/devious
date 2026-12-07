import { router } from 'expo-router';
import { Image, Pressable, StyleSheet, Text, View } from 'react-native';

import { deviationAspectRatio, deviationImageUrl } from '@/lib/deviation-media';
import type { Deviation } from '@/lib/types';

type Props = {
  deviation: Deviation;
  onPress: () => void;
};

export function DeviationCard({ deviation, onPress }: Props) {
  const uri = deviationImageUrl(deviation, 'thumb');
  const ratio = Math.min(Math.max(deviationAspectRatio(deviation), 0.6), 1.6);

  return (
    <Pressable
      style={({ pressed }) => [styles.card, pressed && styles.pressed]}
      onPress={onPress}
      accessibilityRole="button"
      accessibilityLabel={deviation.title || 'Deviation sans titre'}
    >
      <View style={[styles.imageWrapper, { aspectRatio: ratio }]}>
        {uri ? (
          <Image
            source={{ uri }}
            style={StyleSheet.absoluteFill}
            resizeMode="cover"
          />
        ) : (
          <View style={styles.placeholder} />
        )}
      </View>
      <View style={styles.meta}>
        <Text numberOfLines={2} style={styles.title}>
          {deviation.title || 'Sans titre'}
        </Text>
        <Text numberOfLines={1} style={styles.author}>
          {deviation.author?.username ?? 'inconnu'}
        </Text>
      </View>
    </Pressable>
  );
}

/** Convenience wrapper so screens do not repeat the route format. */
export function DeviationTile({ deviation }: { deviation: Deviation }) {
  return (
    <DeviationCard
      deviation={deviation}
      onPress={() => router.push(`/deviation/${deviation.deviationid}`)}
    />
  );
}

const styles = StyleSheet.create({
  card: {
    flex: 1,
    backgroundColor: '#161618',
    borderRadius: 14,
    overflow: 'hidden',
  },
  pressed: {
    opacity: 0.75,
  },
  imageWrapper: {
    width: '100%',
    backgroundColor: '#1f1f23',
  },
  placeholder: {
    flex: 1,
    backgroundColor: '#1f1f23',
  },
  meta: {
    paddingHorizontal: 10,
    paddingVertical: 8,
    gap: 2,
  },
  title: {
    color: '#f5f5f7',
    fontSize: 13,
    fontWeight: '600',
  },
  author: {
    color: '#8b8b93',
    fontSize: 11,
  },
});
