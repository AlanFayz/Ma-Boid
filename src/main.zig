const std = @import("std");
const Io = std.Io;

const rl = @import("rl");
const rlm = @import("rlm");
const rlg = @import("rlg");

const Boid = struct {
    position: rlm.Vector2,
    direction: rlm.Vector2,
    line_color: rl.Color,
    arrow_color: rl.Color,
    line_length: f32 = 10,
    arrow_size: f32 = 15,
    speed: f32 = 50,

    pub fn draw(self: Boid) void {
        const dir = self.direction;
        const end = rlm.Vector2Add(self.position, rlm.Vector2Scale(dir, self.line_length));
        rl.DrawLineEx(@bitCast(self.position), @bitCast(end), 5, self.line_color);

        const tangent = rlm.Vector2{ .x = -dir.y, .y = dir.x };
        const v1 = rlm.Vector2Add(end, rlm.Vector2Scale(tangent, -self.arrow_size));
        const v2 = rlm.Vector2Add(end, rlm.Vector2Scale(dir, self.arrow_size));
        const v3 = rlm.Vector2Add(end, rlm.Vector2Scale(tangent, self.arrow_size));

        rl.DrawTriangle(@bitCast(v3), @bitCast(v2), @bitCast(v1), self.arrow_color);
        rl.DrawTriangle(@bitCast(v1), @bitCast(v2), @bitCast(v3), self.arrow_color);
    }

    pub fn calcVelocity(
        self: *Boid,
        boids: []Boid,
        cohesion_weight: f32,
        alignment_weight: f32,
        separation_weight: f32,
        view_range: f32,
    ) void {
        var center_of_mass = rlm.Vector2Zero();
        var average_heading = rlm.Vector2Zero();
        var steering = rlm.Vector2Zero();
        var count: f32 = 0;

        for (boids) |boid| {
            const distance = self.position.Vector2Distance(boid.position);
            if (self.position.Vector2Equals(boid.position) != 0) continue;
            if (distance <= view_range) {
                center_of_mass = center_of_mass.Vector2Add(boid.position);
                average_heading = average_heading.Vector2Add(boid.direction);

                steering = steering.Vector2Add(self.position.Vector2Subtract(boid.position).Vector2Normalize().Vector2Scale(1 / distance));
                count += 1;
            }
        }

        if (count > 0) {
            steering = steering.Vector2Scale(1 / count)
                .Vector2Normalize()
                .Vector2Scale(separation_weight);

            center_of_mass = center_of_mass.Vector2Scale(1 / count);

            average_heading = average_heading.Vector2Scale(1 / count)
                .Vector2Normalize()
                .Vector2Scale(alignment_weight);

            const cohesion = center_of_mass.Vector2Subtract(self.position)
                .Vector2Normalize()
                .Vector2Scale(cohesion_weight);

            self.direction = self.direction.Vector2Add(cohesion)
                .Vector2Add(average_heading)
                .Vector2Add(steering)
                .Vector2Normalize();
        }
    }

    pub fn update(self: *Boid) void {
        self.position = rlm.Vector2Add(self.position, rlm.Vector2Scale(self.direction, self.speed * rl.GetFrameTime()));
        self.position.x = @mod(self.position.x, @as(f32, @floatFromInt(rl.GetScreenWidth())));
        self.position.y = @mod(self.position.y, @as(f32, @floatFromInt(rl.GetScreenHeight())));
    }
};

fn getRandomFloat(min: f32, max: f32) f32 {
    const rand: f64 = @floatFromInt(rl.GetRandomValue(0, std.math.maxInt(c_int)));
    const norm: f64 = rand / @as(f64, @floatFromInt(std.math.maxInt(c_int)));
    return min + @as(f32, @floatCast(norm)) * (max - min);
}

fn randomVector2(min: rlm.Vector2, max: rlm.Vector2) rlm.Vector2 {
    return .{
        .x = getRandomFloat(min.x, max.x),
        .y = getRandomFloat(min.y, max.y),
    };
}

fn randomColor() rl.Color {
    const val = rl.GetRandomValue(0, std.math.maxInt(c_int)) | 0xFF;
    return rl.GetColor(@bitCast(val));
}

pub fn main() !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();

    var ally = arena.allocator();

    const window_width: usize = 1200;
    const window_height: usize = 600;

    rl.InitWindow(window_width, window_height, "Ma Boid");
    rl.SetWindowState(rl.FLAG_WINDOW_RESIZABLE);

    const boid_pool_size: usize = 100;
    const boid_pool = try ally.alloc(Boid, boid_pool_size);

    for (boid_pool) |*boid| {
        boid.* = .{
            .position = randomVector2(rlm.Vector2Zero(), .{ .x = @floatFromInt(rl.GetScreenWidth()), .y = @floatFromInt(rl.GetScreenHeight()) }),
            .direction = randomVector2(.{ .x = -1, .y = -1 }, .{ .x = 1, .y = 1 }),
            .arrow_color = randomColor(),
            .line_color = randomColor(),
            .speed = 200,
        };
    }

    var cohesion_weight: f32 = 5.0;
    var alignment_weight: f32 = 5.0;
    var separation_weight: f32 = 5.0;
    var view_range: f32 = 100.0;

    rlg.GuiSetAlpha(0.6);

    while (!rl.WindowShouldClose()) {
        rl.BeginDrawing();
        rl.ClearBackground(rl.GetColor(0x000000FF));

        const screen_width: f32 = @floatFromInt(rl.GetScreenWidth());
        const screen_height: f32 = @floatFromInt(rl.GetScreenHeight());

        const slider_width: f32 = 200;
        const slider_height: f32 = 40;
        const spacing: f32 = 90;

        const total_width = (4.0 * slider_width) + (3.0 * spacing);
        const start_x = (screen_width - total_width) / 2.0;

        const bottom_y = screen_height - slider_height - 30.0;

        const offset1 = start_x;
        const offset2 = start_x + (slider_width + spacing);
        const offset3 = start_x + 2.0 * (slider_width + spacing);
        const offset4 = start_x + 3.0 * (slider_width + spacing);

        _ = rlg.GuiSlider(.{ .width = slider_width, .height = slider_height, .x = offset1, .y = bottom_y }, "Cohesion", "", &cohesion_weight, 1, 10);
        _ = rlg.GuiSlider(.{ .width = slider_width, .height = slider_height, .x = offset2, .y = bottom_y }, "Alignment", "", &alignment_weight, 1, 10);
        _ = rlg.GuiSlider(.{ .width = slider_width, .height = slider_height, .x = offset3, .y = bottom_y }, "Separation", "", &separation_weight, 1, 10);
        _ = rlg.GuiSlider(.{ .width = slider_width, .height = slider_height, .x = offset4, .y = bottom_y }, "View Range", "", &view_range, 1.0, 1000);

        for (boid_pool) |*boid| {
            boid.calcVelocity(
                boid_pool,
                cohesion_weight * rl.GetFrameTime(),
                alignment_weight * rl.GetFrameTime(),
                separation_weight * rl.GetFrameTime(),
                view_range,
            );
            boid.update();
            boid.draw();
        }

        rl.EndDrawing();
    }
}
