# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K21-projectile-cache-keyed-only-by-frame'
file = 'rts\Rendering\Env\Particles\ProjectileDrawer.cpp'
target = 'spring'
needsFullMatrix = $true
expectedKinds = @()
expectedExit = 1
# (27 Sep 2026: the repeated expectedKinds key removed - a repeated key broke the hashtable literal and the sweep judged this case with the defaults) expectedKinds = @()
cluster = 'K21: replaced view storage within the same simulation frame'
collector = 'Full matrix: the matched control must pass. For the fault, retain symbols and attribute the raw failure to the stale projectile list; unrelated failures do not qualify.'
find = @('void CProjectileDrawer::UpdateDrawFlags()
{
	ZoneScopedN("ProjectileDrawer::UpdateDrawFlags");

	for_mt(0, renderProjectiles.size(), [this](int i) {
		CProjectile* p = renderProjectiles[i];')
repl = @('void CProjectileDrawer::UpdateDrawFlags()
{
	ZoneScopedN("ProjectileDrawer::UpdateDrawFlags");
	static std::unique_ptr<std::vector<CProjectile*>> publishedView;
	static CProjectile** cachedList = nullptr;
	static size_t cachedCount = 0;
	static int cachedFrame = -100;
	auto replacement = std::make_unique<std::vector<CProjectile*>>(renderProjectiles.begin(), renderProjectiles.end());
	if (cachedFrame != gs->frameNum) {
		cachedList = replacement->data();
		cachedCount = replacement->size();
		cachedFrame = gs->frameNum;
	}
	// Replaces the owning storage even if the simulation frame did not advance.
	publishedView = std::move(replacement);
	CProjectile** retainedProjectiles = cachedList;
	for_mt(0, cachedCount, [this, retainedProjectiles](int i) {
		CProjectile* p = retainedProjectiles[i];')
}
