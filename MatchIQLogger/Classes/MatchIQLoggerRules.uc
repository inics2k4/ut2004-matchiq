//=============================================================================
// MatchIQLoggerRules v1.2
//
// Adds HandleRestartGame() as the PRIMARY finalization hook.
// 
// WHY: GameInfo.RestartGame() calls GameRulesModifiers.HandleRestartGame()
// BEFORE Level.ServerTravel() is called. This fires reliably during:
//   - Normal map end (GoalScore/TimeLimit reached)
//   - Map vote passing (UTComp VotingHandler -> Level.ServerTravel -> RestartGame)
//   - Admin map change
//
// We return false so the restart is NOT blocked - we just observe it.
//
// The fallback chain is:
//   1. HandleRestartGame()  <- earliest, most reliable (here)
//   2. ServerTraveling()    <- fires during ProcessServerTravel
//   3. Destroyed()          <- fires on server shutdown
// All three call Logger.FinalizeLog() which is idempotent (bLogClosed guard).
//=============================================================================
class MatchIQLoggerRules extends GameRules;

var MatchIQLogger Logger;

// -----------------------------------------------------------------------
// HandleRestartGame - fires before Level.ServerTravel on any map change.
// Must return false to allow the restart to proceed.
// -----------------------------------------------------------------------
function bool HandleRestartGame()
{
    if (Logger != None)
        Logger.FinalizeLog("END");

    // Chain to next rules, then return false (don't block restart)
    if (NextGameRules != None)
        NextGameRules.HandleRestartGame();

    return false;
}

// -----------------------------------------------------------------------
// NetDamage
// -----------------------------------------------------------------------
function int NetDamage(
    int                OriginalDamage,
    int                Damage,
    Pawn               Injured,
    Pawn               InstigatedBy,
    vector             HitLocation,
    out vector         Momentum,
    class<DamageType>  DamageType)
{
    local string InjName, InsByName, InsTeam, InjTeam, WeaponName;

    if (Logger != None && !Logger.bLogClosed && !Logger.bInWarmup
        && Logger.bLogDamage && Logger.DataLog != None
        && InstigatedBy != None && Damage > 0)
    {
        if (InstigatedBy.PlayerReplicationInfo != None)
            InsByName = InstigatedBy.PlayerReplicationInfo.PlayerName;
        else
            InsByName = "World";

        if (Injured != None && Injured.PlayerReplicationInfo != None)
            InjName = Injured.PlayerReplicationInfo.PlayerName;
        else
            InjName = "World";

        if (InstigatedBy.PlayerReplicationInfo != None
            && InstigatedBy.PlayerReplicationInfo.Team != None)
            InsTeam = string(InstigatedBy.PlayerReplicationInfo.Team.TeamIndex);
        else
            InsTeam = "-1";

        if (Injured != None && Injured.PlayerReplicationInfo != None
            && Injured.PlayerReplicationInfo.Team != None)
            InjTeam = string(Injured.PlayerReplicationInfo.Team.TeamIndex);
        else
            InjTeam = "-1";

        if (InstigatedBy.Weapon != None)
            WeaponName = string(InstigatedBy.Weapon.Class);
        else
            WeaponName = string(DamageType);

        Logger.DataLog.Logf(
            "DMG"
            $ "|" $ Logger.GameTime()
            $ "|" $ InsByName
            $ "|" $ InsTeam
            $ "|" $ InjName
            $ "|" $ InjTeam
            $ "|" $ Damage
            $ "|" $ WeaponName
            $ "|" $ int(HitLocation.X)
            $ "|" $ int(HitLocation.Y)
            $ "|" $ int(HitLocation.Z)
        );
    }

    if (NextGameRules != None)
        return NextGameRules.NetDamage(OriginalDamage, Damage, Injured,
                                       InstigatedBy, HitLocation, Momentum, DamageType);
    return Damage;
}

// -----------------------------------------------------------------------
// ScoreKill
// -----------------------------------------------------------------------
function ScoreKill(Controller Killer, Controller Killed)
{
    if (Logger != None)
        Logger.LogKill(Killer, Killed);

    if (NextGameRules != None)
        NextGameRules.ScoreKill(Killer, Killed);
}

defaultproperties
{
}
