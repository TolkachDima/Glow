// Ponytail launch control: exercise dyld initialization without touching Facebook.
__attribute__((constructor, used))
static void CleanFeedStage0Initialize(void) {
    __asm__ volatile("" ::: "memory");
}
