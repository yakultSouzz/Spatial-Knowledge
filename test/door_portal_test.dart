import 'package:flutter_test/flutter_test.dart';
import 'package:ske/geometry/block_snap.dart';
import 'package:ske/geometry/door_portal.dart';
import 'package:ske/geometry/walk_world.dart';
import 'package:ske/models/structure_block.dart';

StructureBlock _block({
  String? doorFace,
  double rotY = 0,
}) => StructureBlock(
  structureId: 1,
  sceneId: 2,
  shape: 'box',
  posX: 5,
  posY: 0,
  posZ: 7,
  rotY: rotY,
  sizeW: 6,
  sizeD: 4,
  sizeH: 3,
  doorFace: doorFace,
);

void main() {
  group('doorPortalFor', () {
    test('norte: centro, normal e retorno externo', () {
      final portal = doorPortalFor(_block(doorFace: 'north'))!;
      expect(portal.face, BlockFace.north);
      expect(portal.center.x, 5);
      expect(portal.center.y, 1.5);
      expect(portal.center.z, 5);
      expect(portal.normal.x, 0);
      expect(portal.normal.z, -1);
      expect(portal.outsidePose.x, 5);
      expect(portal.outsidePose.z, closeTo(3.6, 1e-9));
      expect(portal.outsidePose.yaw, 180);
    });

    test('leste: centro, normal e retorno externo', () {
      final portal = doorPortalFor(_block(doorFace: 'east'))!;
      expect(portal.center.x, 8);
      expect(portal.center.z, 7);
      expect(portal.normal.x, 1);
      expect(portal.normal.z, 0);
      expect(portal.outsidePose.x, closeTo(9.4, 1e-9));
      expect(portal.outsidePose.z, 7);
      expect(portal.outsidePose.yaw, 90);
    });

    test('sul: centro, normal e retorno externo', () {
      final portal = doorPortalFor(_block(doorFace: 'south'))!;
      expect(portal.center.z, 9);
      expect(portal.normal.z, 1);
      expect(portal.outsidePose.z, closeTo(10.4, 1e-9));
      expect(portal.outsidePose.yaw, 0);
    });

    test('oeste: centro, normal e retorno externo', () {
      final portal = doorPortalFor(_block(doorFace: 'west'))!;
      expect(portal.center.x, 2);
      expect(portal.normal.x, -1);
      expect(portal.outsidePose.x, closeTo(0.6, 1e-9));
      expect(portal.outsidePose.yaw, -90);
    });

    test('bloco rotacionado gira centro, normal e pose externa', () {
      final portal = doorPortalFor(_block(doorFace: 'north', rotY: 90))!;
      expect(portal.center.x, closeTo(3, 1e-9));
      expect(portal.center.z, closeTo(7, 1e-9));
      expect(portal.normal.x, closeTo(-1, 1e-9));
      expect(portal.normal.z, closeTo(0, 1e-9));
      expect(portal.outsidePose.x, closeTo(1.6, 1e-9));
      expect(portal.outsidePose.z, closeTo(7, 1e-9));
      expect(portal.outsidePose.yaw, closeTo(-90, 1e-9));
    });

    test('sem door_face não gera portal', () {
      expect(doorPortalFor(_block()), isNull);
    });
  });

  group('isNearDoor', () {
    test('detecta aproximação pela face marcada e ignora o lado oposto', () {
      final block = _block(doorFace: 'north');
      expect(
        isNearDoor(const ObserverPose(x: 5, z: 4), block),
        isTrue,
      );
      expect(
        isNearDoor(const ObserverPose(x: 5, z: 0), block),
        isFalse,
      );
      expect(isNearDoor(const ObserverPose(x: 15, z: 4), block), isFalse);
    });

    test('respeita maxDistance e rotação do bloco', () {
      final block = _block(doorFace: 'north', rotY: 90);
      expect(
        isNearDoor(const ObserverPose(x: 2, z: 7), block, maxDistance: 2),
        isTrue,
      );
      expect(
        isNearDoor(const ObserverPose(x: -1, z: 7), block, maxDistance: 2),
        isFalse,
      );
    });
  });

  group('isNearInteriorDoor', () {
    bool near(double x, double z, String? face, {double maxDistance = 1.5}) =>
        isNearInteriorDoor(
          x,
          z,
          face: face,
          width: 4,
          depth: 6,
          maxDistance: maxDistance,
        );

    test('norte: lado de dentro perto e lado de fora ignorado', () {
      expect(interiorDoorCenter('north', 4, 6)!.z, -3);
      expect(near(0.5, -2, 'north'), isTrue);
      expect(near(0, -4, 'north'), isFalse);
      expect(near(0, 0, 'north'), isFalse);
    });

    test('sul: lado de dentro perto e lado de fora ignorado', () {
      expect(interiorDoorCenter('south', 4, 6)!.z, 3);
      expect(near(-0.6, 2, 'south'), isTrue);
      expect(near(0, 4, 'south'), isFalse);
      expect(near(0, 0, 'south'), isFalse);
    });

    test('leste: lado de dentro perto e lado de fora ignorado', () {
      expect(interiorDoorCenter('east', 4, 6)!.x, 2);
      expect(near(0.6, 0, 'east'), isTrue);
      expect(near(2.6, 0, 'east'), isFalse);
      expect(near(0, 0, 'east'), isFalse);
    });

    test('oeste: lado de dentro perto e lado de fora ignorado', () {
      expect(interiorDoorCenter('west', 4, 6)!.x, -2);
      expect(near(-0.6, 0, 'west'), isTrue);
      expect(near(-2.6, 0, 'west'), isFalse);
      expect(near(0, 0, 'west'), isFalse);
    });

    test('face ausente ou inválida nunca fica perto', () {
      expect(near(0, 2, null), isFalse);
      expect(near(0, 2, 'up'), isFalse);
    });
  });
}
