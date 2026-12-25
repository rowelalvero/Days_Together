import type { Container } from './container';

/** For tests: signed out and in no couple, except for what the test supplies. */
export function fakeContainer({ auth, workspace }: { auth?: Partial<Container['auth']>; workspace?: Partial<Container['workspace']> } = {}): Container {
  return {
    auth: {
      currentUser: async () => null,
      signIn: async () => {},
      sendPasswordReset: async () => {},
      openPasswordReset: async () => {},
      setNewPassword: async () => {},
      signOut: async () => {},
      onUserChange: () => () => {},
      ...auth,
    },
    workspace: { getMine: async () => null, ...workspace },
  };
}
