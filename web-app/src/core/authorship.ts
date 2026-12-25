/** Only its author changes what an item says or deletes it. One with no known author is open to both. The server decides; this picks what to offer. */
export const isPartners = (authorId: string | null, userId: string) => authorId !== null && authorId !== userId;
