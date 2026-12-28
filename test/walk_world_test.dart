import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/geometry/walk_world.dart';
import 'package:ske/models/structure_block.dart';

StructureBlock _block({
  double x = 0,
  double y = 0,
  double z = 2,
  double w = 2,
  double d = 0.5,
  double h = 3,
  double rotY = 0,
}) {
  return StructureBlock(
    structureId: 1,
    posX: x,
    posY: y,
    posZ: z,
    sizeW: w,
    sizeD: d,
    sizeH: h,
    rotY: rotY,
  );
}

void main() {
  test('ponto à frente projeta no centro da tela', () {
    final camera = WalkCamera(pose: const ObserverPose());
    final point = camera.project(
      Vec3(0, walkEyeHeight, 10),
      const Size(800, 600),
      600,
    );
    expect(point, isNotNull);
    expect(point!.dx, closeTo(400, 1e-6));
    expect(point.dy, closeTo(300, 1e-6));
  });

  test('pitch é limitado e olhar para cima move o horizonte', () {
    final up = WalkCamera(pose: const ObserverPose(pitch: 90));
    final down = WalkCamera(pose: const ObserverPose(pitch: -90));
    expect(up.pose.pitch, closeTo(walkMaxPitch, 1e-9));
    expect(down.pose.pitch, closeTo(walkMinPitch, 1e-9));
    final forwardUp = up.forward;
    expect(forwardUp.y, greaterThan(0));
    expect(down.forward.y, lessThan(0));
  });

  test('passo para frente e para trás usa o yaw no plano XZ', () {
    final world = WalkWorld(const <StructureBlock>[]);
    const pose = ObserverPose(yaw: 90);
    final forward = world.stepForward(pose, 2);
    expect(forward.x, closeTo(2, 1e-9));
    expect(forward.z, closeTo(0, 1e-9));
    final back = world.stepBack(forward, 2);
    expect(back.x, closeTo(0, 1e-9));
    expect(back.z, closeTo(0, 1e-9));
  });

  test('strafe e giro seguem o yaw e mantem a colisao', () {
    final world = WalkWorld(const <StructureBlock>[]);
    final right = world.stepStrafe(const ObserverPose(), 2);
    expect(right.x, closeTo(2, 1e-9));
    expect(right.z, closeTo(0, 1e-9));
    final side = world.stepStrafe(const ObserverPose(yaw: 90), 2);
    expect(side.x, closeTo(0, 1e-9));
    expect(side.z, closeTo(-2, 1e-9));
    final turned = world.turn(const ObserverPose(), walkDefaultTurn);
    expect(turned.yaw, closeTo(walkDefaultTurn, 1e-9));
    expect(turned.x, 0);
    expect(turned.z, 0);

    final blocked = WalkWorld([_block(w: 4, d: 4, h: 3)]);
    final slid = blocked.stepStrafe(const ObserverPose(z: -2), 5);
    expect(blocked.blocksPose(slid), isFalse);
    expect(slid.x, greaterThanOrEqualTo(2.29));
  });

  test('bloco no chão barra e movimento desliza na parede', () {
    final world = WalkWorld([_block(w: 10)]);
    final blocked = world.stepForward(const ObserverPose(), 5);
    expect(blocked.z, closeTo(1.45, 0.02));
    expect(world.blocksPose(blocked), isFalse);

    final slide = world.stepForward(
      const ObserverPose(x: -1, z: 0, yaw: 45),
      3,
    );
    expect(slide.x, greaterThan(0.5));
    expect(slide.z, lessThanOrEqualTo(1.46));
    expect(world.blocksPose(slide), isFalse);
  });

  test('passa sob bloco flutuante e nunca termina dentro de bloco', () {
    final floating = WalkWorld([_block(y: 2.0, w: 4)]);
    final passed = floating.stepForward(const ObserverPose(), 5);
    expect(passed.z, greaterThan(4));
    expect(floating.blocksPose(passed), isFalse);

    final world = WalkWorld([
      _block(w: 4, d: 4, h: 3),
      _block(x: 2.5, w: 1, d: 1, h: 2),
    ]);
    var pose = const ObserverPose(x: -2, z: -2, yaw: 35);
    for (var i = 0; i < 20; i++) {
      pose = world.stepForward(pose);
      expect(world.blocksPose(pose), isFalse);
    }
  });

  test('grade é global, estável ao andar e tem teto de linhas', () {
    final first = buildGroundGrid(const ObserverPose());
    final moved = buildGroundGrid(const ObserverPose(x: 0.3, z: 0.7));
    for (final line in [...first, ...moved]) {
      final vertical = (line.a.x - line.b.x).abs() < 1e-9;
      final aligned = vertical
          ? (line.a.x / 1.0).roundToDouble() == line.a.x
          : (line.a.z / 1.0).roundToDouble() == line.a.z;
      expect(aligned, isTrue);
    }
    final zero = first.where(
      (line) => (line.a.x - line.b.x).abs() < 1e-9 && line.a.x == 0,
    );
    expect(zero, isNotEmpty);
    expect(zero.first.major, isTrue);

    final capped = buildGroundGrid(
      const ObserverPose(),
      radius: 1000,
      maxLines: 20,
    );
    expect(capped.length, lessThanOrEqualTo(20));
    expect(
      buildGroundGrid(const ObserverPose(), spacing: 0),
      isEmpty,
    );
    expect(
      buildGroundGrid(const ObserverPose(), radius: 0),
      isEmpty,
    );
    final single = buildGroundGrid(
      const ObserverPose(x: 2.4, z: -1.2),
      spacing: 2,
      majorEvery: 3,
      maxLines: 1,
    );
    expect(single.length, 1);
    final line = single.single;
    expect((line.a.x / 2).roundToDouble() * 2, closeTo(line.a.x, 1e-9));
    expect((line.a.z / 2).roundToDouble() * 2, closeTo(line.a.z, 1e-9));
    expect((line.b.z / 2).roundToDouble() * 2, closeTo(line.b.z, 1e-9));
    expect(line.a.x, closeTo(line.b.x, 1e-9));
  });

  test('culling descarta blocos além do raio de desenho', () {
    final blocks = [_block(z: 0), _block(z: 400)];
    final visible = cullBlocksByDistance(blocks, const ObserverPose());
    expect(visible.length, 1);
    expect(visible.single.posZ, 0);
  });

  test('culling considera pegada rotacionada, ordem e distância negativa', () {
    final flat = _block(x: 0, z: 0, w: 10, d: 0.5, rotY: 0);
    final turned = _block(x: 0, z: 0, w: 10, d: 0.5, rotY: 90);
    const pose = ObserverPose(x: 3);
    expect(
      cullBlocksByDistance([flat, turned], pose, maxDistance: 2),
      [flat],
    );
    expect(
      cullBlocksByDistance([turned, flat], pose, maxDistance: 2),
      [flat],
    );
    expect(cullBlocksByDistance([flat], pose, maxDistance: -1), isEmpty);
  });

  test('culling preserva a ordem e aceita bloco no limite do raio', () {
    final blocks = [
      _block(x: 0, z: 0, w: 1, d: 1),
      _block(x: 50, z: 0, w: 1, d: 1),
      _block(x: 0, z: 0, w: 1, d: 1),
    ];
    final visible = cullBlocksByDistance(
      blocks,
      const ObserverPose(),
      maxDistance: 49.5,
    );
    expect(visible.length, 3);
    expect(visible[0], same(blocks[0]));
    expect(visible[1], same(blocks[1]));
    expect(visible[2], same(blocks[2]));
  });

  test('sessão guarda pose por estrutura e criação sem vazar', () {
    WalkPoseSession.clear();
    final createdAt = DateTime(2026, 12, 23, 10, 30);
    const pose = ObserverPose(x: 1.5, z: -2, yaw: 45, pitch: 12);
    WalkPoseSession.save(7, createdAt, pose);
    final saved = WalkPoseSession.read(7, createdAt)!;
    expect(saved.x, 1.5);
    expect(saved.z, -2);
    expect(saved.yaw, 45);
    expect(saved.pitch, 12);
    expect(WalkPoseSession.read(8, createdAt), isNull);
    expect(WalkPoseSession.read(7, createdAt.add(const Duration(seconds: 1))), isNull);
    WalkPoseSession.clear();
    expect(WalkPoseSession.read(7, createdAt), isNull);
  });

  test('pose inicial fica fora da borda olhando para o centro', () {
    final blocks = [_block(z: 0, w: 4, d: 4, h: 3)];
    final pose = initialObserverPose(blocks);
    final bounds = boundsForBlocks(blocks);
    expect(pose.z - bounds.max.z, greaterThanOrEqualTo(10 - 1e-9));
    final camera = WalkCamera(pose: pose);
    final toCenter = (bounds.center - camera.position).normalized();
    expect(camera.forward.dot(toCenter), greaterThan(0.99));
  });
}
