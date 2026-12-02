/// Server-authored achievement rows are shared by gamification and profile, so
/// the entity lives in `shared/domain`; this path stays stable for existing
/// feature imports.
library;

export '../../../../shared/domain/achievements.dart'
    show AchievementEntry, AchievementsData;
