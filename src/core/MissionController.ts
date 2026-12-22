import * as THREE from 'three';
import { EffectsPool } from '../combat/EffectsPool';
import { BoxCollider, GameModeId, MissionStageId } from './types';
import { CivilianRescueGroup } from '../units/CivilianRescueGroup';
import { FactoryRescueGroup } from '../units/FactoryRescueGroup';
import { InfantrySquad } from '../units/InfantrySquad';
import { Mi8Helicopter } from '../units/Mi8Helicopter';
import { TigrSupportUnit } from '../units/TigrSupportUnit';
import { PlayerTank } from '../vehicles/PlayerTank';
import { WorldPhysicsManager } from '../physics/WorldPhysicsManager';
import { MilitaryBaseController } from '../world/MilitaryBaseBuilder';
import { ZombieManager } from '../zombies/ZombieManager';
import { isPositionClearOfColliders } from '../zombies/ZombieNavigation';
import { ZombieClassId } from '../zombies/ZombieTypes';

export interface MissionSnapshot {
  missionLabel: string;
  missionStage: MissionStageId;
  missionObjective: string;
  commanderMessage: string | null;
  mi8Status: 'standby' | 'cooldown' | 'ready' | 'inbound';
  mi8CooldownSec: number;
  tigrStatus: 'standby' | 'cooldown' | 'ready' | 'active';
  tigrCooldownSec: number;
  hordeRemaining?: number;
  hordeTotal?: number;
  civiliansRescued?: number;
  factoryVipRescued?: number;
  outpostProgress: number;
}

const MI8_COOLDOWN_SECONDS = 60;
const TIGR_COOLDOWN_SECONDS = 16;
const CITY_HORDE_TOTAL = 1000;
const CONVOY_ARRIVAL_DURATION_SEC = 6.2;

export class MissionController {
  private mode: GameModeId = 'mission_1';
  private stage: MissionStageId = 'briefing_modal';
  private stageTimer = 0;

  private highwayPackSpawned = false;
  private villageAlertTimer = 0;
  private hordeAlertTimer = 0;
  private bossEliminatedTimer = 0;
  private bossSlainAnnounced = false;
  private citySubWave = 0;
  private cityHordeSpawned = 0;
  private cityHordeKilledBaseline = 0;
  private lastHordeRemaining = CITY_HORDE_TOTAL;
  private outpostProgress = 0;
  private convoyTimer = 0;
  private civiliansRescuedCount = 0;
  private factoryVipRescuedCount = 0;

  private commanderMessage: string | null = null;
  private commanderMsgTimer = 0;

  private mi8Status: 'standby' | 'cooldown' | 'ready' | 'inbound' = 'standby';
  private mi8CooldownTimer = 0;
  private tigrStatus: 'standby' | 'cooldown' | 'ready' | 'active' = 'standby';
  private tigrCooldownTimer = 0;

  private readonly tmpVec = new THREE.Vector3();

  public startMission(
    mode: GameModeId,
    playerTank: PlayerTank,
    zombieManager: ZombieManager,
    infantrySquad: InfantrySquad,
    mi8: Mi8Helicopter,
    militaryBase: MilitaryBaseController,
    worldPhysics: WorldPhysicsManager,
    worldHalfBound: number,
    colliders: readonly BoxCollider[],
    civilianRescue?: CivilianRescueGroup,
    tigrSupport?: TigrSupportUnit,
    factoryRescue?: FactoryRescueGroup
  ): void {
    this.mode = mode;
    this.stageTimer = 0;
    this.highwayPackSpawned = false;
    this.villageAlertTimer = 0;
    this.hordeAlertTimer = 0;
    this.bossEliminatedTimer = 0;
    this.bossSlainAnnounced = false;
    this.citySubWave = 0;
    this.cityHordeSpawned = 0;
    this.cityHordeKilledBaseline = 0;
    this.lastHordeRemaining = CITY_HORDE_TOTAL;
    this.outpostProgress = 0;
    this.convoyTimer = 0;
    this.civiliansRescuedCount = 0;
    this.factoryVipRescuedCount = 0;
    this.mi8Status = 'standby';
    this.mi8CooldownTimer = 0;
    this.tigrStatus = 'standby';
    this.tigrCooldownTimer = 0;
    mi8.reset();
    militaryBase.reset();
    civilianRescue?.reset();
    tigrSupport?.reset();
    factoryRescue?.reset();

    if (mode === 'free_patrol') {
      this.stage = 'free_patrol';
      this.commanderMessage = 'СВОБОДНЫЙ ПАТРУЛЬ: Удерживайте центр Миасса на M1A2 Abrams!';
      this.commanderMsgTimer = 6.5;

      playerTank.setVehicleType('abrams');
      playerTank.setSpawnPosition(0, 2, 0);
      playerTank.resetForNewRun();

      infantrySquad.reset();
      zombieManager.setAutoReinforceEnabled(true);
      zombieManager.resetAllZombies();
      zombieManager.spawnInitialWave(
        playerTank.position,
        colliders,
        worldHalfBound,
        undefined,
        worldPhysics
      );
      return;
    }

    // Mission 1: «Эвакуация...» starting inside Large Western Military Base (-512, 1)
    this.stage = 'briefing_modal';
    this.commanderMessage = null;
    this.commanderMsgTimer = 0;

    playerTank.setVehicleType('btr80');
    playerTank.setSpawnPosition(-512, 1, -Math.PI * 0.5);
    playerTank.resetForNewRun();

    zombieManager.setAutoReinforceEnabled(false);
    zombieManager.resetAllZombies();

    infantrySquad.spawnInitialSquad(playerTank);
  }

  public confirmCommanderBriefing(militaryBase: MilitaryBaseController): void {
    if (this.mode !== 'mission_1' || this.stage !== 'briefing_modal') return;
    this.stage = 'briefing_depart';
    this.stageTimer = 0;
    militaryBase.setGateOpen(true);
    this.setCommanderMessage(
      'Командир базы: «Приказ принят! Выдвигайтесь на БТР-80А по шоссе, зачистите деревню и прикройте эвакуацию гражданских, затем — прорыв в Миасс!»',
      8.5
    );
  }

  private setCommanderMessage(msg: string, durationSec = 7.5): void {
    this.commanderMessage = msg;
    this.commanderMsgTimer = durationSec;
  }

  public getConvoyProgress(): number {
    if (this.stage === 'victory') return 1;
    if (this.stage !== 'convoy_arrival') return 0;
    return Math.min(1, this.convoyTimer / CONVOY_ARRIVAL_DURATION_SEC);
  }

  public callMi8Reinforcement(
    playerTank: PlayerTank,
    mi8: Mi8Helicopter,
    infantrySquad: InfantrySquad,
    worldMinX: number,
    worldHalfBound: number
  ): boolean {
    if (this.mode !== 'mission_1') return false;
    if (this.mi8Status !== 'ready' || mi8.isActive()) return false;

    const launched = mi8.callDrop(
      playerTank.position.x,
      playerTank.position.z,
      worldMinX,
      worldHalfBound,
      (dropX, dropZ) => {
        infantrySquad.deployDropSquad(dropX, dropZ);
        this.setCommanderMessage(
          'Борт МИ-8: «Группа поддержки высажена! Прикрываем броню!»',
          5.5
        );
      }
    );

    if (launched) {
      this.mi8Status = 'inbound';
      this.setCommanderMessage(
        'Командир базы: «Вертолёт МИ-8 вышел на точку сброса. Держитесь!»',
        5.0
      );
    }
    return launched;
  }

  public callTigrReinforcement(
    playerTank: PlayerTank,
    tigrSupport: TigrSupportUnit,
    colliders: readonly BoxCollider[],
    worldPhysics: WorldPhysicsManager,
    worldMinX: number,
    worldHalfBound: number,
    effectsPool?: EffectsPool
  ): boolean {
    if (this.mode !== 'mission_1') return false;
    if (this.tigrStatus !== 'ready' || tigrSupport.isActive()) return false;

    const checker = (x: number, z: number, r: number): boolean =>
      worldPhysics.isPointBlockedForZombie(x, z, r);
    const launched = tigrSupport.deployAround(
      playerTank,
      colliders,
      checker,
      worldMinX,
      worldHalfBound,
      effectsPool,
      worldPhysics
    );
    if (launched) {
      this.tigrStatus = 'active';
      this.setCommanderMessage(
        'Экипаж бронеавтомобиля «Тигр»: «Выходим на позицию! Работаем крупнокалиберным пулемётом 12.7мм!»',
        6.0
      );
    }
    return launched;
  }

  public update(
    dt: number,
    playerTank: PlayerTank,
    zombieManager: ZombieManager,
    infantrySquad: InfantrySquad,
    mi8: Mi8Helicopter,
    militaryBase: MilitaryBaseController,
    worldPhysics: WorldPhysicsManager,
    colliders: readonly BoxCollider[],
    onBossShake: (intensity: number) => void,
    civilianRescue?: CivilianRescueGroup,
    tigrSupport?: TigrSupportUnit,
    factoryRescue?: FactoryRescueGroup
  ): void {
    if (this.commanderMsgTimer > 0) {
      this.commanderMsgTimer = Math.max(0, this.commanderMsgTimer - dt);
      if (this.commanderMsgTimer <= 0) {
        this.commanderMessage = null;
      }
    }

    if (this.mode !== 'mission_1') return;
    if (this.stage === 'briefing_modal') return;

    this.stageTimer += dt;
    if (civilianRescue) {
      this.civiliansRescuedCount = civilianRescue.getBoardedCount();
    }
    if (factoryRescue) {
      this.factoryVipRescuedCount = factoryRescue.getBoardedCount();
    }

    // Track infantry loss -> 60s Mi-8 infantry drop & 16s GAZ "Тигр" MG jeep reinforcement
    const aliveInfantry = infantrySquad.getAliveCount();
    const inCutsceneBuild = this.stage === 'build_outpost';
    const tigrAlive = tigrSupport?.isActive() ?? false;

    if (tigrAlive) {
      this.tigrStatus = 'active';
      this.tigrCooldownTimer = 0;
    } else if (aliveInfantry > 0) {
      this.tigrStatus = 'standby';
      this.tigrCooldownTimer = 0;
    } else if (!inCutsceneBuild && this.stage !== 'convoy_arrival' && this.stage !== 'victory') {
      if (this.tigrStatus === 'standby' || this.tigrStatus === 'active') {
        this.tigrStatus = 'cooldown';
        this.tigrCooldownTimer = TIGR_COOLDOWN_SECONDS;
      } else if (this.tigrStatus === 'cooldown') {
        this.tigrCooldownTimer = Math.max(0, this.tigrCooldownTimer - dt);
        if (this.tigrCooldownTimer <= 0) {
          this.tigrStatus = 'ready';
          this.setCommanderMessage(
            'Штаб: «Пехота потеряна — бронеавтомобиль «Тигр» с пулемётом готов! Жмите ВЫЗВАТЬ ТИГР!»',
            6.5
          );
        }
      }
    }

    if (aliveInfantry > 0 && !mi8.isActive()) {
      this.mi8Status = 'standby';
      this.mi8CooldownTimer = 0;
    } else if (aliveInfantry === 0 && !mi8.isActive()) {
      if (inCutsceneBuild) {
        this.mi8Status = 'inbound';
        this.mi8CooldownTimer = 0;
        mi8.callDrop(-14, -10, -540, 136, (dropX, dropZ) => {
          infantrySquad.deployDropSquad(dropX, dropZ);
          this.setCommanderMessage(
            'Борт МИ-8: «Инженерный десант высажен на площадь! Приступаем к сборке блокпоста!»',
            6.0
          );
        });
      } else if (this.mi8Status === 'standby' || this.mi8Status === 'inbound') {
        this.mi8Status = 'cooldown';
        this.mi8CooldownTimer = MI8_COOLDOWN_SECONDS;
        this.setCommanderMessage(
          'Связист: «Отряд пехоты погиб! Через 16с выйдет джип «Тигр» с пулемётом, борт МИ-8 через 60с!»',
          7.0
        );
      } else if (this.mi8Status === 'cooldown') {
        this.mi8CooldownTimer = Math.max(0, this.mi8CooldownTimer - dt);
        if (this.mi8CooldownTimer <= 0) {
          this.mi8Status = 'ready';
          this.setCommanderMessage(
            'Командир базы: «Вертолёт МИ-8 готов к вылету! Жмите кнопку ВЫЗВАТЬ МИ-8!»',
            6.5
          );
        }
      }
    }

    const px = playerTank.position.x;
    const zSummary = zombieManager.getTelemetrySummary();
    const boss = zombieManager.getBossTelemetry();

    switch (this.stage) {
      case 'briefing_depart': {
        if (this.stageTimer >= 0.4 || px > -490) {
          militaryBase.setGateOpen(true);
        }
        if (px > -462) {
          this.stage = 'highway_recon';
          this.stageTimer = 0;
          this.highwayPackSpawned = false;
          zombieManager.spawnCustomZombie(-442, -2.5, playerTank.position, 'CIVILIAN', true, worldPhysics, 'slow');
          zombieManager.spawnCustomZombie(-424, 3.0, playerTank.position, 'RUNNER', true, worldPhysics, 'aggressive');
          zombieManager.spawnCustomZombie(-408, -1.8, playerTank.position, 'CIVILIAN', true, worldPhysics, 'slow');
          zombieManager.spawnCustomZombie(-395, 2.5, playerTank.position, 'SOLDIER', true, worldPhysics, 'aggressive');
          this.setCommanderMessage(
            'Наводчик: «Шоссе завалено разбитой техникой! Впереди длинный участок до посёлка — отряд на броне готов к бою!»',
            7.5
          );
        }
        break;
      }

      case 'highway_recon': {
        if (!this.highwayPackSpawned && (px > -392 || zSummary.aliveCount === 0)) {
          this.highwayPackSpawned = true;
          const pack: [number, number, ZombieClassId, 'aggressive' | 'slow'][] = [
            [-382, -3.5, 'CIVILIAN', 'slow'],
            [-378, 3.2, 'RUNNER', 'aggressive'],
            [-374, 0.2, 'SOLDIER', 'aggressive'],
            [-370, -4.0, 'POLICE', 'slow'],
            [-366, 3.8, 'RUNNER', 'aggressive'],
            [-364, -1.8, 'CIVILIAN', 'slow']
          ];
          for (const [sx, sz, cls, beh] of pack) {
            zombieManager.spawnCustomZombie(sx, sz, playerTank.position, cls, true, worldPhysics, beh);
          }
          this.setCommanderMessage(
            'Разведка: «На въезде в большой посёлок прорыв заражённых! Гражданские укрылись на центральной площади!»',
            6.5
          );
        }

        if (px > -356) {
          this.stage = 'village_clear';
          this.stageTimer = 0;
          this.villageAlertTimer = 0;
          this.spawnVillageWave(zombieManager, worldPhysics, playerTank.position, colliders);
          this.setCommanderMessage(
            'Командир базы: «Деревня кишит зомби! Зачистите посёлок, чтобы армейский Урал-4320 прорвался за гражданскими!»',
            8.5
          );
        }
        break;
      }

      case 'village_clear': {
        this.villageAlertTimer += dt;
        if (this.villageAlertTimer >= 2.0 && zSummary.aliveCount > 0) {
          this.villageAlertTimer = 0;
          zombieManager.notifySoundEvent(playerTank.position, 150);
        }

        if (zSummary.aliveCount === 0) {
          this.stage = 'village_rescue';
          this.stageTimer = 0;
          civilianRescue?.startRescue();
          this.setCommanderMessage(
            'Командир базы: «Посёлок зачищен! На площадь входит военный Урал-4320 — проводим эвакуацию мирных жителей!»',
            8.5
          );
        }
        break;
      }

      case 'village_rescue': {
        const rescueFinished = civilianRescue ? civilianRescue.isRescueFinished() : this.stageTimer >= 5.0;
        if (rescueFinished || this.stageTimer >= 16.5) {
          this.stage = 'city_escalation';
          this.stageTimer = 0;
          this.citySubWave = 0;
          const stretch2: [number, number, ZombieClassId, 'aggressive' | 'slow'][] = [
            [-194, 2.2, 'POLICE', 'aggressive'],
            [-186, -3.5, 'CIVILIAN', 'slow'],
            [-178, 2.8, 'RUNNER', 'aggressive'],
            [-170, -1.5, 'SOLDIER', 'aggressive'],
            [-162, 3.6, 'ARMORED', 'slow'],
            [-152, -2.8, 'CIVILIAN', 'slow'],
            [-144, 1.2, 'RUNNER', 'aggressive'],
            [-136, -2.2, 'SOLDIER', 'slow']
          ];
          for (const [sx, sz, cls, beh] of stretch2) {
            zombieManager.spawnCustomZombie(sx, sz, playerTank.position, cls, true, worldPhysics, beh);
          }
          this.setCommanderMessage(
            'Водитель Урала: «Гражданские на борту, уходим на базу!» Командир: «Выдвигайтесь в Миасс к автозаводу УРАЛ!»',
            8.5
          );
        }
        break;
      }

      case 'city_escalation': {
        if (this.citySubWave === 0 && (px > -126 || zSummary.aliveCount <= 2)) {
          this.citySubWave = 1;
          this.spawnStreetCluster(zombieManager, worldPhysics, playerTank.position, -86, 0, 20, [
            'CIVILIAN', 'RUNNER', 'SOLDIER', 'POLICE', 'CIVILIAN', 'ARMORED', 'RUNNER'
          ]);
          this.setCommanderMessage(
            'Наводчик: «Проспект Автозаводцев в Миассе! Прорываемся мимо мостов через реку к центру!»',
            7.0
          );
        }

        if (this.citySubWave === 1 && (px > -68 || zSummary.aliveCount <= 4)) {
          this.citySubWave = 2;
          this.spawnStreetCluster(zombieManager, worldPhysics, playerTank.position, -42, -8, 24, [
            'SOLDIER', 'POLICE', 'RUNNER', 'CIVILIAN', 'ARMORED', 'BRUTE', 'CIVILIAN', 'RUNNER'
          ]);
          this.setCommanderMessage(
            'Радар: «Массовое скопление биоцелей со всех улиц Миасса! Приготовиться к штурму!»',
            7.0
          );
        }

        if (this.citySubWave === 2 && (px > -24 || zSummary.aliveCount <= 6)) {
          this.stage = 'city_horde';
          this.stageTimer = 0;
          this.hordeAlertTimer = 0;
          this.cityHordeKilledBaseline = zSummary.killedCount;
          this.cityHordeSpawned = this.spawnCityHordeBatch(
            zombieManager,
            worldPhysics,
            playerTank.position,
            colliders,
            220
          );
          this.lastHordeRemaining = CITY_HORDE_TOTAL;
          onBossShake(0.45);
          this.setCommanderMessage(
            'ТРЕВОГА: «ОРДА ДО 1000 ЗАРАЖЁННЫХ ПРОРВАЛАСЬ В МИАСС СО ВСЕХ УЛИЦ! ДЕРЖАТЬ ОБОРОНУ!»',
            9.0
          );
        }
        break;
      }

      case 'city_horde': {
        this.hordeAlertTimer += dt;
        if (this.hordeAlertTimer >= 1.5 && zSummary.aliveCount > 0) {
          this.hordeAlertTimer = 0;
          zombieManager.notifySoundEvent(playerTank.position, 380);
        }

        const hordeKilled = Math.max(0, zSummary.killedCount - this.cityHordeKilledBaseline);
        this.lastHordeRemaining = Math.max(
          zSummary.aliveCount,
          Math.max(0, CITY_HORDE_TOTAL - hordeKilled)
        );
        this.lastHordeRemaining = Math.min(CITY_HORDE_TOTAL, this.lastHordeRemaining);

        const cap = Math.max(165, zombieManager.getTargetActiveCount() - 4);
        if (this.cityHordeSpawned < CITY_HORDE_TOTAL && zSummary.aliveCount < cap) {
          const need = Math.min(
            18,
            CITY_HORDE_TOTAL - this.cityHordeSpawned,
            cap - zSummary.aliveCount
          );
          if (need > 0) {
            this.cityHordeSpawned += this.spawnCityHordeBatch(
              zombieManager,
              worldPhysics,
              playerTank.position,
              colliders,
              need
            );
          }
        }

        if (this.cityHordeSpawned >= CITY_HORDE_TOTAL && zSummary.aliveCount <= 14) {
          this.stage = 'final_horde_boss';
          this.stageTimer = 0;
          this.hordeAlertTimer = 0;
          this.bossEliminatedTimer = 0;
          this.bossSlainAnnounced = false;

          // Spawn Boss safely east of Central Square + 14 final escorts
          this.spawnStreetCluster(zombieManager, worldPhysics, playerTank.position, 22, -12, 14, [
            'RUNNER', 'ARMORED', 'SOLDIER', 'POLICE', 'RUNNER'
          ]);

          const checker = (x: number, z: number, r: number): boolean =>
            worldPhysics.isPointBlockedForZombie(x, z, r);
          let bossX = 24;
          let bossZ = -18;
          if (!isPositionClearOfColliders(bossX, bossZ, 1.6, colliders, checker)) {
            bossX = 20;
            bossZ = -4;
          }
          zombieManager.spawnBossMutant(bossX, bossZ, playerTank.position, worldPhysics);
          onBossShake(0.75);
          this.setCommanderMessage(
            'КРИТИЧЕСКАЯ УГРОЗА: «АЛЬФА-МУТАНТ ПРОРВАЛСЯ НА ПЛОЩАДЬ! ОГОНЬ ИЗ ВСЕХ СТВОЛОВ!»',
            8.5
          );
        }
        break;
      }

      case 'final_horde_boss': {
        this.hordeAlertTimer += dt;
        if (this.hordeAlertTimer >= 1.5 && zSummary.aliveCount > 0) {
          this.hordeAlertTimer = 0;
          zombieManager.notifySoundEvent(playerTank.position, 320);
        }

        if (!boss.active) {
          this.bossEliminatedTimer += dt;
          if (!this.bossSlainAnnounced && zSummary.aliveCount > 0) {
            this.bossSlainAnnounced = true;
            this.setCommanderMessage(
              'Наводчик: «АЛЬФА-МУТАНТ УНИЧТОЖЕН! Добиваем остатки — затем прорыв к заводу УРАЛ!»',
              6.0
            );
          }

          const shouldStartFactoryRescue =
            zSummary.aliveCount === 0 ||
            (this.bossEliminatedTimer >= 3.2 && zSummary.aliveCount <= 5) ||
            this.bossEliminatedTimer >= 9.0;

          if (shouldStartFactoryRescue) {
            zombieManager.routRemainingForCutscene();
            this.stage = 'factory_rescue';
            this.stageTimer = 0;
            this.hordeAlertTimer = 0;
            factoryRescue?.activate(zombieManager, playerTank.position, worldPhysics, colliders);
            this.setCommanderMessage(
              'Командир базы: «Срочный приказ! Прорвитесь через мост на север к автозаводу УРАЛ и эвакуируйте руководство на бронеавтомобиле «Тигр»!»',
              9.0
            );
          }
        }
        break;
      }

      case 'factory_rescue': {
        this.hordeAlertTimer += dt;
        if (this.hordeAlertTimer >= 2.0 && zSummary.aliveCount > 0) {
          this.hordeAlertTimer = 0;
          zombieManager.notifySoundEvent(playerTank.position, 220);
        }

        const rescued = factoryRescue ? factoryRescue.isRescueFinished() : this.stageTimer >= 6.0;
        if (rescued) {
          zombieManager.routRemainingForCutscene();
          this.stage = 'build_outpost';
          this.stageTimer = 0;
          this.outpostProgress = 0;
          infantrySquad.setConstructingOutpost(true);
          this.setCommanderMessage(
            'Отряд: «Руководство завода УРАЛ спасено! Возводим блокпост на площади с вышками, пулемётными гнёздами и палаткой!»',
            8.0
          );
        }
        break;
      }

      case 'build_outpost': {
        const pPos = playerTank.position;
        const inOutpostFootprint = Math.abs(pPos.x) < 11.2 && pPos.z > -33.2 && pPos.z < -18.5;
        const inConvoyLane =
          pPos.z > -19.2 &&
          pPos.z < 7.2 &&
          (Math.abs(pPos.x + 13.5) < 5.5 ||
            Math.abs(pPos.x - 13.5) < 5.5 ||
            (pPos.z < -13.0 && Math.abs(pPos.x + 8.5) < 4.2) ||
            (pPos.z > -1.0 && pPos.z < 6.2 && pPos.x < 17.0));
        if (inOutpostFootprint || inConvoyLane) {
          const blend = 1 - Math.exp(-3.2 * dt);
          pPos.x = THREE.MathUtils.lerp(pPos.x, -7.2, blend);
          pPos.z = THREE.MathUtils.lerp(pPos.z, -10.2, blend);
          playerTank.hullYaw = THREE.MathUtils.lerp(playerTank.hullYaw, -0.35, blend);
          playerTank.syncVisualTransform();
        }

        if (aliveInfantry > 0) {
          infantrySquad.setConstructingOutpost(true);
          const buildRate = Math.max(0.14, 0.095 + aliveInfantry * 0.014) * dt;
          this.outpostProgress = Math.min(1, this.outpostProgress + buildRate);
          militaryBase.setOutpostProgress(this.outpostProgress);

          if (this.outpostProgress >= 1) {
            this.stage = 'convoy_arrival';
            this.convoyTimer = 0;
            infantrySquad.setConstructingOutpost(false);
            militaryBase.setConvoyProgress(0.01);
            this.setCommanderMessage(
              'Связист: «Укрепрайон возведён! На площадь прибывает КамАЗ и командирский броневик «Тигр» с антеннами!»',
              6.5
            );
          }
        } else {
          infantrySquad.setConstructingOutpost(false);
        }
        break;
      }

      case 'convoy_arrival': {
        this.convoyTimer += dt;
        const p = Math.min(1, this.convoyTimer / CONVOY_ARRIVAL_DURATION_SEC);
        militaryBase.setConvoyProgress(p);
        if (p >= 1) {
          this.stage = 'victory';
          this.setCommanderMessage(
            'Командир базы: «Отличная работа! Жители и руководство завода спасены, укрепрайон в Миассе готов!»',
            12.0
          );
        }
        break;
      }

      case 'victory':
        break;
    }
  }

  private spawnVillageWave(
    zombieManager: ZombieManager,
    worldPhysics: WorldPhysicsManager,
    playerPos: THREE.Vector3,
    colliders: readonly BoxCollider[]
  ): void {
    const checker = (x: number, z: number, r: number): boolean => worldPhysics.isPointBlockedForZombie(x, z, r);
    // 36 mixed aggressive & slow zombies distributed across the 18-house expanded Village (-352 .. -212)
    const anchors: [number, number][] = [
      [-342, 4], [-334, -14], [-324, 18], [-314, -18],
      [-302, 2], [-294, -22], [-286, 14], [-276, -6],
      [-268, 12], [-260, -20], [-252, -3], [-244, 22],
      [-236, -18], [-228, 6], [-220, -22], [-214, 12],
      [-298, 28], [-258, 32]
    ];
    const palette: ZombieClassId[] = [
      'CIVILIAN', 'RUNNER', 'SOLDIER', 'POLICE', 'CIVILIAN', 'ARMORED', 'RUNNER', 'CIVILIAN', 'BRUTE'
    ];

    for (let i = 0; i < 36; i++) {
      const a = anchors[i % anchors.length];
      const ang = (i * 2.39996) % (Math.PI * 2);
      const rad = 1.4 + (i % 3) * 1.1;
      let sx = a[0] + Math.cos(ang) * rad;
      let sz = a[1] + Math.sin(ang) * rad;
      if (!isPositionClearOfColliders(sx, sz, 0.75, colliders, checker)) {
        sx = -272 + Math.cos(ang) * 4.5;
        sz = -2.0 + Math.sin(ang) * 3.0;
      }
      const cls = palette[i % palette.length];
      const beh: 'aggressive' | 'slow' = i % 9 < 4 || cls === 'RUNNER' ? 'aggressive' : 'slow';
      zombieManager.spawnCustomZombie(sx, sz, playerPos, cls, true, worldPhysics, beh);
    }
  }

  private spawnCityHordeBatch(
    zombieManager: ZombieManager,
    worldPhysics: WorldPhysicsManager,
    playerPos: THREE.Vector3,
    colliders: readonly BoxCollider[],
    maxToSpawn: number
  ): number {
    const checker = (x: number, z: number, r: number): boolean => worldPhysics.isPointBlockedForZombie(x, z, r);
    // Converge from all Miass directions: West/East Prospekt, Bridges & Ural Plant gate, South Skver, Square corners
    const streetCorridors: readonly [number, number][] = [
      [-108, 2], [-92, 4], [-78, -6], [-56, 8], [-44, -14],
      [42, 4], [58, -6], [76, 8], [94, -4], [112, 3],
      [-61, -56], [61, -56], [-61, -78], [61, -78],
      [-26, -64], [26, -64], [0, -88], [-32, -92], [32, -92],
      [-38, 36], [0, 44], [38, 36], [-68, 52], [68, 52],
      [-24, 78], [24, 78], [-86, 62], [86, 62], [-28, -26], [28, -26]
    ];
    const palette: ZombieClassId[] = [
      'CIVILIAN', 'RUNNER', 'SOLDIER', 'POLICE', 'CIVILIAN',
      'ARMORED', 'RUNNER', 'CIVILIAN', 'SOLDIER', 'BRUTE'
    ];

    let spawned = 0;
    const strideOffset = this.cityHordeSpawned;
    for (let i = 0; i < maxToSpawn; i++) {
      const idx = strideOffset + i;
      const c = streetCorridors[(idx * 7) % streetCorridors.length];
      const ring = Math.floor(idx / streetCorridors.length);
      const ang = (idx * 2.39996) % (Math.PI * 2);
      const rad = 1.6 + (ring % 4) * 2.1;
      let sx = THREE.MathUtils.clamp(c[0] + Math.cos(ang) * rad, -138, 138);
      let sz = THREE.MathUtils.clamp(c[1] + Math.sin(ang) * rad, -134, 134);

      const pdx = sx - playerPos.x;
      const pdz = sz - playerPos.z;
      if (pdx * pdx + pdz * pdz < 22 * 22) {
        const alt = streetCorridors[(idx + 11) % streetCorridors.length];
        sx = THREE.MathUtils.clamp(alt[0], -134, 134);
        sz = THREE.MathUtils.clamp(alt[1], -130, 130);
      }

      if (!isPositionClearOfColliders(sx, sz, 0.72, colliders, checker)) {
        sx = THREE.MathUtils.clamp(c[0], -132, 132);
        sz = THREE.MathUtils.clamp(c[1], -128, 128);
        if (!isPositionClearOfColliders(sx, sz, 0.72, colliders, checker)) {
          sx = (idx % 2 === 0 ? -1 : 1) * (36 + (idx % 12) * 3.4);
          sz = ((idx % 7) - 3) * 2.0;
        }
      }

      const cls = palette[idx % palette.length];
      const beh: 'aggressive' | 'slow' = idx % 10 < 4 || cls === 'RUNNER' ? 'aggressive' : 'slow';
      const entity = zombieManager.spawnCustomZombie(sx, sz, playerPos, cls, true, worldPhysics, beh);
      if (!entity) break;
      spawned++;
    }
    return spawned;
  }

  private spawnStreetCluster(
    zombieManager: ZombieManager,
    worldPhysics: WorldPhysicsManager,
    playerPos: THREE.Vector3,
    centerX: number,
    centerZ: number,
    count: number,
    palette: readonly ZombieClassId[]
  ): void {
    const anchors: readonly [number, number][] = [
      [0, 0],
      [-12, -8],
      [12, -8],
      [-16, 12],
      [16, 12],
      [24, -12],
      [0, -14],
      [28, 8]
    ];

    for (let i = 0; i < count; i++) {
      const a = anchors[i % anchors.length];
      const ang = (i * 2.39996) % (Math.PI * 2);
      const rad = 1.6 + (i % 4) * 1.4;
      const sx = THREE.MathUtils.clamp(centerX + a[0] + Math.cos(ang) * rad, -132, 132);
      const sz = THREE.MathUtils.clamp(centerZ + a[1] + Math.sin(ang) * rad, -128, 128);
      this.tmpVec.copy(playerPos);
      const cls = palette[i % palette.length];
      const beh: 'aggressive' | 'slow' = i % 2 === 0 ? 'aggressive' : 'slow';
      zombieManager.spawnCustomZombie(sx, sz, this.tmpVec, cls, true, worldPhysics, beh);
    }
  }

  public getSnapshot(aliveZombiesCount = 0): MissionSnapshot {
    if (this.mode === 'free_patrol') {
      return {
        missionLabel: 'СВОБОДНЫЙ БОЙ · M1A2 ABRAMS',
        missionStage: 'free_patrol',
        missionObjective: 'Обороняйте проспект Автозаводцев от бесконечных волн',
        commanderMessage: this.commanderMessage,
        mi8Status: 'standby',
        mi8CooldownSec: 0,
        tigrStatus: 'standby',
        tigrCooldownSec: 0,
        outpostProgress: 0
      };
    }

    let missionObjective = '';
    switch (this.stage) {
      case 'briefing_modal':
        missionObjective = 'Брифинг командира военной базы';
        break;
      case 'briefing_depart':
        missionObjective = 'Выезжайте на БТР-80А с военной базы по шоссе на восток';
        break;
      case 'highway_recon':
        missionObjective = 'Продвигайтесь по трассе к большому посёлку';
        break;
      case 'village_clear':
        missionObjective = `Зачистите посёлок от зомби (осталось: ${aliveZombiesCount})`;
        break;
      case 'village_rescue':
        missionObjective = `Эвакуация гражданских на Урал-4320 (${this.civiliansRescuedCount}/6)`;
        break;
      case 'city_escalation':
        missionObjective = 'Пробивайтесь в центр Миасса мимо завода УРАЛ';
        break;
      case 'city_horde':
        missionObjective = `Отразите орду Миасса (${this.lastHordeRemaining} / ${CITY_HORDE_TOTAL})`;
        break;
      case 'final_horde_boss':
        missionObjective = 'Уничтожьте босса АЛЬФА-МУТАНТ и остатки орды';
        break;
      case 'factory_rescue':
        missionObjective = `Спасите руководство завода УРАЛ (${this.factoryVipRescuedCount}/4)`;
        break;
      case 'build_outpost':
        missionObjective =
          this.mi8Status !== 'standby' && this.outpostProgress < 1
            ? 'Дождитесь МИ-8 с пехотой для постройки блокпоста'
            : `Возведение блокпоста с вышками и ДОТами: ${Math.round(this.outpostProgress * 100)}%`;
        break;
      case 'convoy_arrival':
        missionObjective = 'Встречайте колонну: КамАЗ и командирский «Тигр» с антеннами';
        break;
      case 'victory':
        missionObjective = 'Миссия «Эвакуация...» выполнена!';
        break;
      default:
        missionObjective = 'Оборона сектора';
    }

    return {
      missionLabel: 'МИССИЯ 1: ЭВАКУАЦИЯ...',
      missionStage: this.stage,
      missionObjective,
      commanderMessage: this.commanderMessage,
      mi8Status: this.mi8Status,
      mi8CooldownSec: Math.ceil(this.mi8CooldownTimer),
      tigrStatus: this.tigrStatus,
      tigrCooldownSec: Math.ceil(this.tigrCooldownTimer),
      hordeRemaining: this.stage === 'city_horde' ? this.lastHordeRemaining : undefined,
      hordeTotal: this.stage === 'city_horde' ? CITY_HORDE_TOTAL : undefined,
      civiliansRescued: this.civiliansRescuedCount,
      factoryVipRescued: this.factoryVipRescuedCount,
      outpostProgress: Math.round(this.outpostProgress * 100)
    };
  }
}
