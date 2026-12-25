import { withActions, type Container, type Ports } from './container';

/** Calling a method the test didn't supply fails by name. */
function only<T extends object>(port: string, given: Partial<T> = {}): T {
  return new Proxy(given as T, {
    get(target, method) {
      if (method in target) return target[method as keyof T];
      return () => Promise.reject(new Error(`This test supplies no ${port}.${String(method)}`));
    },
  });
}

/** For tests: signed out, in no couple and sending no notices, except for what the test supplies. */
export function fakeContainer(given: { [P in keyof Ports]?: Partial<Ports[P]> } = {}): Container {
  return withActions({
    auth: {
      currentUser: async () => null,
      signIn: async () => {},
      sendPasswordReset: async () => {},
      openPasswordReset: async () => {},
      setNewPassword: async () => {},
      signOut: async () => {},
      onUserChange: () => () => {},
      ...given.auth,
    },
    workspace: { getMine: async () => null, ...given.workspace },
    notices: { notify: async () => {}, ...given.notices },
    live: { follow: () => () => {}, meet: () => () => {}, ...given.live },
    memories: only('memories', given.memories),
    deletionRequests: only('deletionRequests', given.deletionRequests),
    bucketList: only('bucketList', given.bucketList),
    calendar: only('calendar', given.calendar),
    anniversary: only('anniversary', given.anniversary),
    chat: only('chat', given.chat),
    photoFiles: only('photoFiles', given.photoFiles),
    photoKeyOpener: only('photoKeyOpener', given.photoKeyOpener),
    settings: only('settings', given.settings),
    dailyQuestions: only('dailyQuestions', given.dailyQuestions),
    photoKeys: { load: async () => null, save: async () => {}, ...given.photoKeys },
  });
}
