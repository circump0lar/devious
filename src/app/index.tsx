import { router, Stack } from 'expo-router';
import { useCallback, useEffect, useRef, useState } from 'react';
import {
  ActivityIndicator,
  Pressable,
  StyleSheet,
  Text,
  View,
} from 'react-native';

import { DeviationGrid, GridEmpty } from '@/components/DeviationGrid';
import { fetchBrowse, type BrowseKind } from '@/lib/api';
import { useAuth } from '@/lib/auth';
import { errorMessage } from '@/lib/format';
import type { Deviation } from '@/lib/types';

const PAGE_SIZE = 24;

const TABS: { key: BrowseKind; label: string }[] = [
  { key: 'home', label: 'Accueil' },
  { key: 'newest', label: 'Nouveautés' },
  { key: 'popular', label: 'Populaires' },
];

type FeedState = {
  items: Deviation[];
  offset: number;
  hasMore: boolean;
  status: 'loading' | 'ready' | 'refreshing' | 'error';
  error?: string;
};

const INITIAL_STATE: FeedState = {
  items: [],
  offset: 0,
  hasMore: true,
  status: 'loading',
};

export default function FeedScreen() {
  const { state } = useAuth();

  return (
    <>
      <Stack.Screen
        options={{
          headerRight:
            state.status === 'signed-in' ? () => <HeaderActions /> : undefined,
        }}
      />
      {state.status === 'loading' ? (
        <View style={styles.centered}>
          <ActivityIndicator color="#05cc47" />
        </View>
      ) : state.status === 'signed-out' ? (
        <SignInView />
      ) : (
        <FeedView />
      )}
    </>
  );
}

function HeaderActions() {
  return (
    <View style={styles.headerActions}>
      <Pressable
        onPress={() => router.push('/search')}
        accessibilityRole="button"
        accessibilityLabel="Parcourir un tag"
      >
        <Text style={styles.headerAction}>Tags</Text>
      </Pressable>
      <Pressable
        onPress={() => router.push('/me')}
        accessibilityRole="button"
        accessibilityLabel="Mon compte"
      >
        <Text style={styles.headerAction}>Moi</Text>
      </Pressable>
    </View>
  );
}

function SignInView() {
  const { signIn } = useAuth();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSignIn = useCallback(async () => {
    setBusy(true);
    setError(null);
    try {
      await signIn();
    } catch (caught) {
      setError(errorMessage(caught));
    } finally {
      setBusy(false);
    }
  }, [signIn]);

  return (
    <View style={styles.centered}>
      <Text style={styles.hero}>Devious</Text>
      <Text style={styles.lead}>
        Un client Android non officiel pour DeviantArt, construit sur l&apos;API
        publique.
      </Text>
      <Text style={styles.hint}>
        La connexion se fait sur deviantart.com, dans ton navigateur. L&apos;app
        ne voit jamais ton mot de passe et ne demande que les droits
        <Text style={styles.hintStrong}> basic</Text>,
        <Text style={styles.hintStrong}> browse</Text> et
        <Text style={styles.hintStrong}> user</Text>.
      </Text>

      <Pressable
        style={({ pressed }) => [
          styles.primaryButton,
          (pressed || busy) && styles.primaryButtonPressed,
        ]}
        onPress={handleSignIn}
        disabled={busy}
        accessibilityRole="button"
      >
        {busy ? (
          <ActivityIndicator color="#06120a" />
        ) : (
          <Text style={styles.primaryButtonLabel}>Se connecter avec DeviantArt</Text>
        )}
      </Pressable>

      {error ? <Text style={styles.error}>{error}</Text> : null}
    </View>
  );
}

function FeedView() {
  const { getAccessToken } = useAuth();
  const [kind, setKind] = useState<BrowseKind>('home');
  const [feed, setFeed] = useState<FeedState>(INITIAL_STATE);

  const loadingMore = useRef(false);
  const requestId = useRef(0);

  const loadFirstPage = useCallback(
    async (target: BrowseKind, mode: 'initial' | 'refresh') => {
      const id = ++requestId.current;
      setFeed((previous) => ({
        ...previous,
        status: mode === 'refresh' ? 'refreshing' : 'loading',
        error: undefined,
      }));

      try {
        const token = await getAccessToken();
        const page = await fetchBrowse(target, 0, PAGE_SIZE, token);
        if (id !== requestId.current) return;

        setFeed({
          items: page.results ?? [],
          offset: page.next_offset ?? (page.results?.length ?? 0),
          hasMore: Boolean(page.has_more),
          status: 'ready',
        });
      } catch (caught) {
        if (id !== requestId.current) return;
        setFeed((previous) => ({
          ...previous,
          status: 'error',
          error: errorMessage(caught),
        }));
      }
    },
    [getAccessToken],
  );

  useEffect(() => {
    void loadFirstPage(kind, 'initial');
  }, [kind, loadFirstPage]);

  const loadMore = useCallback(async () => {
    if (loadingMore.current || feed.status !== 'ready' || !feed.hasMore) return;

    loadingMore.current = true;
    const id = requestId.current;

    try {
      const token = await getAccessToken();
      const page = await fetchBrowse(kind, feed.offset, PAGE_SIZE, token);
      if (id !== requestId.current || page.results?.length === 0) return;

      setFeed((previous) => ({
        ...previous,
        items: [...previous.items, ...(page.results ?? [])],
        offset:
          page.next_offset ?? previous.offset + (page.results?.length ?? 0),
        hasMore: Boolean(page.has_more),
      }));
    } catch {
      // Keep the page; the next scroll attempt retries.
    } finally {
      loadingMore.current = false;
    }
  }, [feed.hasMore, feed.offset, feed.status, getAccessToken, kind]);

  const tabs = (
    <View style={styles.tabs}>
      {TABS.map((tab) => {
        const active = tab.key === kind;
        return (
          <Pressable
            key={tab.key}
            onPress={() => {
              if (!active) setKind(tab.key);
            }}
            style={[styles.tab, active && styles.tabActive]}
            accessibilityRole="tab"
            accessibilityState={{ selected: active }}
          >
            <Text style={[styles.tabLabel, active && styles.tabLabelActive]}>
              {tab.label}
            </Text>
          </Pressable>
        );
      })}
    </View>
  );

  return (
    <DeviationGrid
      items={feed.items}
      header={tabs}
      refreshing={feed.status === 'refreshing'}
      onRefresh={() => void loadFirstPage(kind, 'refresh')}
      onEndReached={() => void loadMore()}
      footer={
        feed.status === 'loading' || (feed.hasMore && feed.items.length > 0) ? (
          <ActivityIndicator style={styles.footerSpinner} color="#05cc47" />
        ) : null
      }
      empty={
        <GridEmpty>
          {feed.status === 'error' ? (
            <Text style={styles.emptyText}>
              {feed.error ?? 'Chargement impossible.'}
            </Text>
          ) : feed.status === 'loading' ? (
            <ActivityIndicator color="#05cc47" />
          ) : (
            <Text style={styles.emptyText}>Rien à afficher ici.</Text>
          )}
        </GridEmpty>
      }
    />
  );
}

const styles = StyleSheet.create({
  centered: {
    flex: 1,
    alignItems: 'center',
    justifyContent: 'center',
    paddingHorizontal: 28,
    gap: 14,
  },
  hero: {
    color: '#f5f5f7',
    fontSize: 34,
    fontWeight: '700',
    letterSpacing: 0.5,
  },
  lead: {
    color: '#c8c8cf',
    fontSize: 15,
    lineHeight: 21,
    textAlign: 'center',
  },
  hint: {
    color: '#7d7d86',
    fontSize: 12,
    lineHeight: 18,
    textAlign: 'center',
  },
  hintStrong: {
    color: '#a9a9b2',
    fontWeight: '600',
  },
  primaryButton: {
    marginTop: 8,
    backgroundColor: '#05cc47',
    paddingHorizontal: 22,
    paddingVertical: 14,
    borderRadius: 12,
    minWidth: 260,
    alignItems: 'center',
  },
  primaryButtonPressed: {
    opacity: 0.7,
  },
  primaryButtonLabel: {
    color: '#06120a',
    fontWeight: '700',
    fontSize: 15,
  },
  error: {
    color: '#ff6b6b',
    fontSize: 13,
    textAlign: 'center',
  },
  headerActions: {
    flexDirection: 'row',
    gap: 18,
    paddingRight: 16,
  },
  headerAction: {
    color: '#05cc47',
    fontSize: 14,
    fontWeight: '600',
  },
  tabs: {
    flexDirection: 'row',
    gap: 8,
    paddingBottom: 12,
  },
  tab: {
    paddingHorizontal: 14,
    paddingVertical: 7,
    borderRadius: 999,
    backgroundColor: '#161618',
  },
  tabActive: {
    backgroundColor: '#05cc47',
  },
  tabLabel: {
    color: '#a9a9b2',
    fontSize: 13,
    fontWeight: '600',
  },
  tabLabelActive: {
    color: '#06120a',
  },
  footerSpinner: {
    paddingVertical: 24,
  },
  emptyText: {
    color: '#8b8b93',
    fontSize: 14,
    textAlign: 'center',
  },
});
