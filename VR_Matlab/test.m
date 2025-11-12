%% Step 1: Load the LSL library
disp('Loading LSL library...');
lib = lsl_loadlib();

%% Step 2: Resolve the HeartRate and RRinterval streams
disp('Resolving LSL streams...');
result_HeartRate = {};
result_RRinterval = {};

while isempty(result_HeartRate) || isempty(result_RRinterval)
    result_HeartRate = lsl_resolve_byprop(lib, 'name', 'HeartRate');
    result_RRinterval = lsl_resolve_byprop(lib, 'name', 'RRinterval');
    pause(1);
end

disp('Streams found! Connecting...');

%% Step 3: Create inlets
inlet_HR = lsl_inlet(result_HeartRate{1});
inlet_RR = lsl_inlet(result_RRinterval{1});
disp('Connected to HeartRate and RRinterval streams.');


%% Step 4: Setup figure for live plotting
window_length = 30; % seconds
Fs = 5; % expected sampling frequency (approx for HR data)
buffer_size = window_length * Fs;

HR_buffer = nan(1, buffer_size);
RR_buffer = nan(1, buffer_size);
time_buffer = linspace(-window_length, 0, buffer_size);

figure_handle = figure('Name', 'Real-Time HR and RR Interval', 'NumberTitle', 'off');
tiledlayout(2,1);

ax1 = nexttile;
hHR = plot(ax1, time_buffer, HR_buffer, 'r', 'LineWidth', 1.5);
xlabel(ax1, 'Time (s)');
ylabel(ax1, 'Heart Rate (BPM)');
title(ax1, 'Real-Time Heart Rate');
grid(ax1, 'on');
ylim(ax1, [40 180]);

ax2 = nexttile;
hRR = plot(ax2, time_buffer, RR_buffer, 'b', 'LineWidth', 1.5);
xlabel(ax2, 'Time (s)');
ylabel(ax2, 'RR Interval (ms)');
title(ax2, 'Real-Time RR Interval');
grid(ax2, 'on');
ylim(ax2, [400 1500]);

disp('Starting real-time display...');

%% Step 5: Real-time acquisition loop
start_time = tic;
while ishandle(figure_handle)
    % Pull samples (non-blocking)
    [HR_sample, HR_ts] = inlet_HR.pull_sample(0.0);
    [RR_sample, RR_ts] = inlet_RR.pull_sample(0.0);

    % Update buffers
    if ~isempty(HR_sample)
        HR_buffer = [HR_buffer(2:end), HR_sample];
    end
    if ~isempty(RR_sample)
        RR_buffer = [RR_buffer(2:end), RR_sample];
    end

    % Update plots
    set(hHR, 'YData', HR_buffer);
    set(hRR, 'YData', RR_buffer);
    drawnow limitrate;
end

disp('Streaming stopped.');
