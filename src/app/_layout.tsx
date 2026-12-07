import { Stack } from 'expo-router';
import { StatusBar } from 'expo-status-bar';

import { AuthProvider } from '@/lib/auth';

const BACKGROUND = '#0b0b0d';

export default function RootLayout() {
  return (
    <AuthProvider>
      <StatusBar style="light" />
      <Stack
        screenOptions={{
          headerStyle: { backgroundColor: BACKGROUND },
          headerTintColor: '#f5f5f7',
          headerTitleStyle: { fontWeight: '600' },
          contentStyle: { backgroundColor: BACKGROUND },
        }}
      >
        <Stack.Screen name="index" options={{ title: 'Devious' }} />
        <Stack.Screen name="search" options={{ title: 'Tag' }} />
        <Stack.Screen name="me" options={{ title: 'Mon compte' }} />
        <Stack.Screen
          name="deviation/[id]"
          options={{ title: 'Deviation', headerBackTitle: 'Retour' }}
        />
      </Stack>
    </AuthProvider>
  );
}
