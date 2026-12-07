import { Image, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';

import { useAuth } from '@/lib/auth';
import { CLIENT_ID, IS_CONFIGURED, REDIRECT_URI, SCOPES } from '@/lib/config';

export default function AccountScreen() {
  const { state, signOut } = useAuth();

  if (state.status !== 'signed-in') {
    return (
      <View style={styles.centered}>
        <Text style={styles.muted}>Connecte-toi depuis l&apos;onglet Accueil.</Text>
      </View>
    );
  }

  const { user, session } = state;

  return (
    <ScrollView contentContainerStyle={styles.content}>
      <View style={styles.profile}>
        {user.usericon ? (
          <Image source={{ uri: user.usericon }} style={styles.avatar} />
        ) : null}
        <View>
          <Text style={styles.username}>{user.username}</Text>
          <Text style={styles.muted}>id {user.userid}</Text>
        </View>
      </View>

      <View style={styles.card}>
        <Text style={styles.cardTitle}>Session</Text>
        <Text style={styles.muted}>
          {session.expiresAt
            ? `Jeton valable jusqu'à ${new Date(session.expiresAt).toLocaleTimeString('fr-FR')}`
            : 'Jeton sans date d’expiration connue'}
        </Text>
        <Text style={styles.muted}>
          {session.refreshToken
            ? 'Renouvellement automatique actif.'
            : 'Pas de refresh token : reconnexion manuelle après expiration.'}
        </Text>
      </View>

      <View style={styles.card}>
        <Text style={styles.cardTitle}>Application OAuth</Text>
        <Text style={styles.muted}>Client id : {IS_CONFIGURED ? CLIENT_ID : 'non défini'}</Text>
        <Text style={styles.muted}>Redirect URI : {REDIRECT_URI}</Text>
        <Text style={styles.muted}>Scopes : {SCOPES.join(', ')}</Text>
      </View>

      <Pressable
        style={styles.signOut}
        onPress={() => void signOut()}
        accessibilityRole="button"
      >
        <Text style={styles.signOutLabel}>Se déconnecter</Text>
      </Pressable>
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
    padding: 18,
    gap: 16,
  },
  profile: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 14,
  },
  avatar: {
    width: 64,
    height: 64,
    borderRadius: 32,
    backgroundColor: '#1f1f23',
  },
  username: {
    color: '#f5f5f7',
    fontSize: 20,
    fontWeight: '700',
  },
  card: {
    backgroundColor: '#161618',
    borderRadius: 14,
    padding: 16,
    gap: 6,
  },
  cardTitle: {
    color: '#f5f5f7',
    fontSize: 14,
    fontWeight: '700',
    marginBottom: 4,
  },
  muted: {
    color: '#8b8b93',
    fontSize: 12,
    lineHeight: 18,
  },
  signOut: {
    backgroundColor: '#2a1416',
    borderRadius: 12,
    paddingVertical: 13,
    alignItems: 'center',
  },
  signOutLabel: {
    color: '#ff6b6b',
    fontWeight: '700',
    fontSize: 14,
  },
});
