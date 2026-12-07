import { useCallback, useRef, useState } from 'react';
import {
  ActivityIndicator,
  Pressable,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';

import { DeviationGrid, GridEmpty } from '@/components/DeviationGrid';
import { fetchTagFeed } from '@/lib/api';
import { useAuth } from '@/lib/auth';
import { errorMessage } from '@/lib/format';
import type { Deviation } from '@/lib/types';

const PAGE_SIZE = 24;

type State = {
  tag: string;
  items: Deviation[];
  offset: number;
  hasMore: boolean;
  status: 'idle' | 'loading' | 'ready' | 'error';
  error?: string;
};

const INITIAL: State = {
  tag: '',
  items: [],
  offset: 0,
  hasMore: true,
  status: 'idle',
};

export default function SearchScreen() {
  const { getAccessToken } = useAuth();
  const [input, setInput] = useState('');
  const [state, setState] = useState<State>(INITIAL);

  const loadingMore = useRef(false);
  const requestId = useRef(0);

  const search = useCallback(
    async (tag: string) => {
      const cleaned = tag.trim().replace(/^#/, '');
      if (!cleaned) return;

      const id = ++requestId.current;
      setState({ ...INITIAL, tag: cleaned, status: 'loading' });

      try {
        const token = await getAccessToken();
        const page = await fetchTagFeed(cleaned, 0, PAGE_SIZE, token);
        if (id !== requestId.current) return;

        setState({
          tag: cleaned,
          items: page.results ?? [],
          offset: page.next_offset ?? (page.results?.length ?? 0),
          hasMore: Boolean(page.has_more),
          status: 'ready',
        });
      } catch (caught) {
        if (id !== requestId.current) return;
        setState({
          ...INITIAL,
          tag: cleaned,
          status: 'error',
          error: errorMessage(caught),
        });
      }
    },
    [getAccessToken],
  );

  const loadMore = useCallback(async () => {
    if (loadingMore.current || state.status !== 'ready' || !state.hasMore) {
      return;
    }

    loadingMore.current = true;
    const id = requestId.current;

    try {
      const token = await getAccessToken();
      const page = await fetchTagFeed(
        state.tag,
        state.offset,
        PAGE_SIZE,
        token,
      );
      if (id !== requestId.current || page.results?.length === 0) return;

      setState((previous) => ({
        ...previous,
        items: [...previous.items, ...(page.results ?? [])],
        offset:
          page.next_offset ?? previous.offset + (page.results?.length ?? 0),
        hasMore: Boolean(page.has_more),
      }));
    } catch {
      // Retried on the next scroll.
    } finally {
      loadingMore.current = false;
    }
  }, [
    getAccessToken,
    state.hasMore,
    state.offset,
    state.status,
    state.tag,
  ]);

  const header = (
    <View style={styles.header}>
      <View style={styles.searchRow}>
        <TextInput
          value={input}
          onChangeText={setInput}
          onSubmitEditing={() => void search(input)}
          placeholder="digital painting, cosplay, pixelart…"
          placeholderTextColor="#6a6a72"
          style={styles.input}
          autoCapitalize="none"
          autoCorrect={false}
          returnKeyType="search"
        />
        <Pressable
          onPress={() => void search(input)}
          style={styles.submit}
          accessibilityRole="button"
        >
          <Text style={styles.submitLabel}>Go</Text>
        </Pressable>
      </View>
      {state.status === 'ready' ? (
        <Text style={styles.caption}>
          #{state.tag} · {state.items.length} résultat
          {state.items.length > 1 ? 's' : ''}
        </Text>
      ) : null}
    </View>
  );

  return (
    <DeviationGrid
      items={state.items}
      header={header}
      onEndReached={() => void loadMore()}
      footer={
        state.status === 'ready' && state.hasMore ? (
          <ActivityIndicator style={styles.spinner} color="#05cc47" />
        ) : null
      }
      empty={
        <GridEmpty>
          {state.status === 'loading' ? (
            <ActivityIndicator color="#05cc47" />
          ) : state.status === 'error' ? (
            <Text style={styles.emptyText}>
              {state.error ?? 'Recherche impossible.'}
            </Text>
          ) : (
            <Text style={styles.emptyText}>
              Cherche un tag pour parcourir ses deviations.
            </Text>
          )}
        </GridEmpty>
      }
    />
  );
}

const styles = StyleSheet.create({
  header: {
    gap: 10,
    paddingBottom: 12,
  },
  searchRow: {
    flexDirection: 'row',
    gap: 8,
  },
  input: {
    flex: 1,
    backgroundColor: '#161618',
    borderRadius: 12,
    paddingHorizontal: 14,
    paddingVertical: 11,
    color: '#f5f5f7',
    fontSize: 14,
  },
  submit: {
    backgroundColor: '#05cc47',
    borderRadius: 12,
    paddingHorizontal: 18,
    justifyContent: 'center',
  },
  submitLabel: {
    color: '#06120a',
    fontWeight: '700',
    fontSize: 14,
  },
  caption: {
    color: '#8b8b93',
    fontSize: 12,
  },
  spinner: {
    paddingVertical: 24,
  },
  emptyText: {
    color: '#8b8b93',
    fontSize: 14,
    textAlign: 'center',
  },
});
