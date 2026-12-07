import { FlatList, RefreshControl, StyleSheet, View } from 'react-native';
import type { ReactElement } from 'react';

import { DeviationTile } from '@/components/DeviationCard';
import type { Deviation } from '@/lib/types';

const GAP = 10;

type Props = {
  items: Deviation[];
  header?: ReactElement | null;
  footer?: ReactElement | null;
  empty?: ReactElement | null;
  refreshing?: boolean;
  onRefresh?: () => void;
  onEndReached?: () => void;
};

export function DeviationGrid({
  items,
  header,
  footer,
  empty,
  refreshing = false,
  onRefresh,
  onEndReached,
}: Props) {
  return (
    <FlatList
      data={items}
      keyExtractor={(item) => item.deviationid}
      renderItem={({ item }) => <DeviationTile deviation={item} />}
      numColumns={2}
      columnWrapperStyle={styles.row}
      contentContainerStyle={styles.content}
      ListHeaderComponent={header ?? undefined}
      ListFooterComponent={footer ?? undefined}
      ListEmptyComponent={empty ?? undefined}
      onEndReached={onEndReached}
      onEndReachedThreshold={0.6}
      refreshControl={
        onRefresh ? (
          <RefreshControl
            refreshing={refreshing}
            onRefresh={onRefresh}
            tintColor="#05cc47"
            colors={['#05cc47']}
            progressBackgroundColor="#161618"
          />
        ) : undefined
      }
      keyboardShouldPersistTaps="handled"
    />
  );
}

const styles = StyleSheet.create({
  content: {
    paddingHorizontal: 12,
    paddingBottom: 32,
    gap: GAP,
  },
  row: {
    gap: GAP,
  },
});

export function GridEmpty({ children }: { children: ReactElement }) {
  return <View style={emptyStyles.wrapper}>{children}</View>;
}

const emptyStyles = StyleSheet.create({
  wrapper: {
    paddingVertical: 48,
    alignItems: 'center',
  },
});
