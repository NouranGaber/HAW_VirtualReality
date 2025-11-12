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

%% Step 4: Setup UDP connection to Unity
try
    udpSender = udpport("datagram", "IPV4"); % Local port for acknowledgment (if needed)
    unityIp = "127.0.0.1"; % Unity's IP address (localhost)
    unityPort = 54321;     % Match Unity's receiving port
    disp("UDP sender initialized successfully.");
catch ME
    disp("Error initializing UDP sender:");
    disp(ME.message);
    return;
end

%% Step 5: Setup figure for live plotting
window_length = 30; % seconds
Fs = 5; % expected sampling frequency (approx)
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

disp('Starting real-time display and UDP streaming...');

%% Step 6: Real-time loop
while ishandle(figure_handle)
    [HR_sample, ~] = inlet_HR.pull_sample(0.0);
    [RR_sample, ~] = inlet_RR.pull_sample(0.0);

    if ~isempty(HR_sample)
        HR_buffer = [HR_buffer(2:end), HR_sample];
    end
    if ~isempty(RR_sample)
        RR_buffer = [RR_buffer(2:end), RR_sample];
    end

    % Send both values to Unity
    if ~isempty(HR_sample) && ~isempty(RR_sample)
        message = sprintf('HR:%.2f,RR:%.2f', HR_sample, RR_sample);
        try
            write(udpSender, message, "string", unityIp, unityPort);
            fprintf('Sent to Unity -> %s\n', message);
        catch ME
            warning('Failed to send UDP data: %s', ME.message);
        end
    end

    % Update plot
    set(hHR, 'YData', HR_buffer);
    set(hRR, 'YData', RR_buffer);
    drawnow limitrate;
end

disp('Streaming and UDP sending stopped.');
