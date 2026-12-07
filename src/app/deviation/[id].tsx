import * as Linking from 'expo-linking';
import { useLocalSearchParams } from 'expo-router';
import { useEffect, useState } from 'react';
import {
  ActivityIndicator,
  Image,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  View,
} from 'react-native';

import { fetchDeviation } from '@/lib/api';
import { useAuth } from '@/lib/auth';
import { deviationImageUrl } from '@/lib/deviation-media';
import { errorMessage, formatCount, formatPublishedTime } from '@/lib/format';
import type { Deviation } from '@/lib/types';

export default function DeviationScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const { getAccessToken } = useAuth();

  const [deviation, setDeviation] = useState<Deviation | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;

    (async () => {
      try {
        const token = await getAccessToken();
        const result = await fetchDeviation(id, token);
        if (!cancelled) setDeviation(result);
      } catch (caught) {
        if (!cancelled) setError(errorMessage(caught));
      }
    })();

    return () => {
      cancelled = true;
    };
  }, [getAccessToken, id]);

  if (error) {
    return (
      <View style={styles.centered}>
        <Text style={styles.error}>{error}</Text>
      </View>
    );
  }

  if (!deviation) {
    return (
      <View style={styles.centered}>
        <ActivityIndicator color="#05cc47" />
      </View>
    );
  }

  const uri = deviationImageUrl(deviation, 'full');
  const source = deviation.content ?? deviation.preview;
  const ratio =
    source?.width && source?.height
      ? Math.min(Math.max(source.width / source.height, 0.5), 2)
      : 1;

  return (
    <ScrollView contentContainerStyle={styles.content}>
      {uri ? (
        <Image
          source={{ uri }}
          style={[styles.image, { aspectRatio: ratio }]}
          resizeMode="contain"
        />
      ) : (
        <View style={[styles.image, styles.imageFallback]}>
          <Text style={styles.emptyText}>Aperçu indisponible</Text>
        </View>
      )}

      <View style={styles.body}>
        <Text style={styles.title}>{deviation.title || 'Sans titre'}</Text>

        <View style={styles.authorRow}>
          {deviation.author?.usericon ? (
            <Image
              source={{ uri: deviation.author.usericon }}
              style={styles.avatar}
            />
          ) : null}
          <Text style={styles.author}>
            {deviation.author?.username ?? 'inconnu'}
          </Text>
          {deviation.is_mature ? (
            <View style={styles.badge}>
              <Text style={styles.badgeLabel}>Mature</Text>
            </View>
          ) : null}
        </View>

        <Text style={styles.meta}>
          {formatPublishedTime(deviation.published_time)}
          {deviation.category_path ? ` · ${deviation.category_path}` : ''}
        </Text>

        <View style={styles.stats}>
          <Text style={styles.stat}>
            ♥ {formatCount(deviation.stats?.favourites)}
          </Text>
          <Text style={styles.stat}>
            💬 {formatCount(deviation.stats?.comments)}
          </Text>
          {deviation.is_downloadable ? (
            <Text style={styles.stat}>⤓ téléchargeable</Text>
          ) : null}
        </View>

        {uri ? (
          <Pressable
            style={styles.secondaryButton}
            onPress={() => void Linking.openURL(uri)}
            accessibilityRole="button"
          >
            <Text style={styles.secondaryLabel}>Ouvrir l&apos;image en grand</Text>
          </Pressable>
        ) : null}

        {deviation.url ? (
          <Pressable
            style={styles.primaryButton}
            onPress={() => void Linking.openURL(deviation.url as string)}
            accessibilityRole="button"
          >
            <Text style={styles.primaryLabel}>Voir sur DeviantArt</Text>
          </Pressable>
        ) : null}
      </View>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  centered: {
    flex: 1,
    alignItems: 'center',
    justifyContent: 'center',
    padding: 24,
  },
  content: {
    paddingBottom: 40,
  },
  image: {
    width: '100%',
    backgroundColor: '#000',
  },
  imageFallback: {
    aspectRatio: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  body: {
    padding: 18,
    gap: 12,
  },
  title: {
    color: '#f5f5f7',
    fontSize: 20,
    fontWeight: '700',
  },
  authorRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
  },
  avatar: {
    width: 28,
    height: 28,
    borderRadius: 14,
    backgroundColor: '#1f1f23',
  },
  author: {
    color: '#c8c8cf',
    fontSize: 14,
    fontWeight: '600',
  },
  badge: {
    backgroundColor: '#3a2a12',
    paddingHorizontal: 8,
    paddingVertical: 2,
    borderRadius: 999,
  },
  badgeLabel: {
    color: '#f0b429',
    fontSize: 11,
    fontWeight: '700',
  },
  meta: {
    color: '#7d7d86',
    fontSize: 12,
  },
  stats: {
    flexDirection: 'row',
    gap: 16,
  },
  stat: {
    color: '#a9a9b2',
    fontSize: 13,
  },
  primaryButton: {
    marginTop: 6,
    backgroundColor: '#05cc47',
    borderRadius: 12,
    paddingVertical: 13,
    alignItems: 'center',
  },
  primaryLabel: {
    color: '#06120a',
    fontWeight: '700',
    fontSize: 14,
  },
  secondaryButton: {
    backgroundColor: '#161618',
    borderRadius: 12,
    paddingVertical: 13,
    alignItems: 'center',
  },
  secondaryLabel: {
    color: '#e2e2e8',
    fontWeight: '600',
    fontSize: 14,
  },
  error: {
    color: '#ff6b6b',
    fontSize: 14,
    textAlign: 'center',
  },
  emptyText: {
    color: '#6a6a72',
    fontSize: 13,
  },
});
