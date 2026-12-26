// Reference run for tools/physics_check.gd, using the web sim's own TypeScript.
// Transpile carPhysics/trackGeometry/carSetup/laneLine.ts (web repo tsc, --module es2020) to .mjs
// next to this file (relative imports ending in .mjs), then: node physics_check_ts.mjs tracks/sample.json
import fs from "node:fs";
import { buildTrack } from "./trackGeometry.mjs";
import { createCarState, stepCar } from "./carPhysics.mjs";
import { DEFAULT_SETUP, deriveSetup } from "./carSetup.mjs";
import { buildDistanceField, marshalPose } from "./laneLine.mjs";
const t = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const track = buildTrack(t.placedPieces, t.trackLength, t.trackWidth, t.directionArrow);
const out = [];
out.push(["start", track.start.x, track.start.y, track.start.heading]);
out.push(["line", track.startLine.a.x, track.startLine.a.y, track.startLine.b.x, track.startLine.b.y]);
const car = createCarState(track.start.x, track.start.y, track.start.heading);
const DT = 1 / 500;
for (let i = 1; i <= 6000; i += 1) {
  const s = i * DT;
  const input = { throttle: s < 4 ? 1 : s < 5 ? 0 : 0.7, brake: s >= 4 && s < 5 ? 0.6 : 0, steer: Math.sin(s * 1.3) * (s > 1.5 ? 1 : 0.2) };
  stepCar(car, input, "club", DT, track.segments, track.circles, undefined, track.bumps);
  if (i % 500 === 0) out.push(["step", i, car.x, car.y, car.heading, car.vx, car.vy, car.yawRate, car.roll, car.pitch]);
}
const car2 = createCarState(1.2, 5.25, 0);
for (let i = 1; i <= 8000; i += 1) {
  const s = i * DT;
  stepCar(car2, { throttle: 0.45 + 0.2 * Math.sin(s * 0.7), brake: s % 3 < 0.3 ? 0.4 : 0, steer: 0.3 * Math.sin(s * 0.9) }, "beginner", DT, track.segments, track.circles, undefined, track.bumps);
  if (i % 800 === 0) out.push(["step2", i, car2.x, car2.y, car2.heading, car2.vx, car2.vy, car2.yawRate, car2.roll, car2.pitch, car2.steer, car2.throttle]);
}
const car3 = createCarState(track.start.x, track.start.y, track.start.heading);
for (let i = 1; i <= 6000; i += 1) {
  const s = i * DT;
  stepCar(car3, { throttle: s % 2.5 < 1.6 ? 1 : 0, brake: s % 5 > 4.6 ? 0.5 : 0, steer: Math.sin(s * 1.3) * (s > 1.5 ? 1 : 0.2) }, "frontie", DT, track.segments, track.circles, undefined, track.bumps);
  if (i % 500 === 0) out.push(["step3", i, car3.x, car3.y, car3.heading, car3.vx, car3.vy, car3.yawRate, car3.roll, car3.pitch]);
}
const car4 = createCarState(track.start.x, track.start.y, track.start.heading);
for (let i = 1; i <= 6000; i += 1) {
  const s = i * DT;
  stepCar(car4, { throttle: s % 2.5 < 1.6 ? 1 : 0, brake: s % 5 > 4.6 ? 0.5 : 0, steer: Math.sin(s * 1.3) * (s > 1.5 ? 1 : 0.2) }, "mtc", DT, track.segments, track.circles, undefined, track.bumps);
  if (i % 500 === 0) out.push(["step4", i, car4.x, car4.y, car4.heading, car4.vx, car4.vy, car4.yawRate, car4.roll, car4.pitch]);
}
const car6 = createCarState(track.start.x, track.start.y, track.start.heading);
for (let i = 1; i <= 6000; i += 1) {
  const s = i * DT;
  stepCar(car6, { throttle: s % 2.5 < 1.6 ? 1 : 0, brake: s % 5 > 4.6 ? 0.5 : 0, steer: Math.sin(s * 1.3) * (s > 1.5 ? 1 : 0.2) }, "f1", DT, track.segments, track.circles, undefined, track.bumps);
  if (i % 500 === 0) out.push(["step6", i, car6.x, car6.y, car6.heading, car6.vx, car6.vy, car6.yawRate, car6.roll, car6.pitch]);
}
const car7 = createCarState(track.start.x, track.start.y, track.start.heading);
for (let i = 1; i <= 6000; i += 1) {
  const s = i * DT;
  stepCar(car7, { throttle: s % 2.5 < 1.6 ? 1 : 0, brake: s % 5 > 4.6 ? 0.5 : 0, steer: Math.sin(s * 1.3) * (s > 1.5 ? 1 : 0.2) }, "classic", DT, track.segments, track.circles, undefined, track.bumps);
  if (i % 500 === 0) out.push(["step7", i, car7.x, car7.y, car7.heading, car7.vx, car7.vy, car7.yawRate, car7.roll, car7.pitch]);
}
const car8 = createCarState(track.start.x, track.start.y, track.start.heading);
for (let i = 1; i <= 6000; i += 1) {
  const s = i * DT;
  stepCar(car8, { throttle: s % 2.5 < 1.6 ? 1 : 0, brake: s % 5 > 4.6 ? 0.8 : 0, steer: Math.sin(s * 1.3) * (s > 1.5 ? 1 : 0.2) }, "tc5", DT, track.segments, track.circles, undefined, track.bumps);
  if (i % 500 === 0) out.push(["step8", i, car8.x, car8.y, car8.heading, car8.vx, car8.vy, car8.yawRate, car8.roll, car8.pitch, car8.lock, car8.lockF, car8.spin]);
}
for (const [motor, motorTiming] of [["17.5T", 40], ["21.5T", 55]]) {
  const derived5 = deriveSetup({ ...DEFAULT_SETUP, motor, motorTiming });
  const car5 = createCarState(track.start.x, track.start.y, track.start.heading);
  for (let i = 1; i <= 3000; i += 1) {
    const s = i * DT;
    stepCar(car5, { throttle: s % 2.5 < 1.6 ? 1 : 0, brake: s % 5 > 4.6 ? 0.5 : 0, steer: Math.sin(s * 1.3) * (s > 1.5 ? 1 : 0.2) }, "mtc", DT, track.segments, track.circles, derived5, track.bumps);
    if (i % 500 === 0) out.push(["step5", i, car5.x, car5.y, car5.heading, car5.vx, car5.vy, car5.yawRate, car5.roll, car5.pitch]);
  }
}
const field = buildDistanceField(track, t.trackLength, t.trackWidth);
for (const p of [[3, 3, 0.4], [6, 5.3, 2], [10.5, 4, -1], [car.x, car.y, car.heading]]) {
  const m = marshalPose(field, { x: p[0], y: p[1], heading: p[2] }, null);
  out.push(["marshal", m.x, m.y, m.heading, field.at(p[0], p[1])]);
}
console.log(out.map((r) => r.map((v) => (typeof v === "number" ? v.toPrecision(12) : v)).join(" ")).join("\n"));
