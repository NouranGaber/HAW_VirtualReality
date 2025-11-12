% addpath('C:\Users\jean6\Desktop\Numerical Math\liblsl-Matlab\bin')
% Load the LSL library
lib = lsl_loadlib();

% Resolve the stream
disp('Resolving stream...');
result_HeartRate = {};
result_RRinterval = {};

while isempty(result_HeartRate)
    result_HeartRate = lsl_resolve_byprop(lib, 'name', 'HeartRate');
    result_RRinterval = lsl_resolve_byprop(lib, 'name', 'RRinterval');
    pause(1);
end

% Open an inlet to receive data
disp('Opening an inlet...');
inlet = lsl_inlet(result_HeartRate{1});
inlet_RRinterval= lsl_inlet(result_RRinterval{1});
disp('Now receiving data...');

% Parameters
Fs = 260; % Sampling frequency
buffer_size = 15 * Fs; % Buffer for the last 15 seconds
data_buffer = zeros(1, buffer_size);
time_buffer = linspace(0, 15, buffer_size);
scaling_factor = 1; % Scale raw values to mV

% Initialize figure
figure_handle = figure('Name', 'Real-Time HeartRate Plot', 'NumberTitle', 'off');
h = plot(time_buffer, data_buffer, 'b');
xlabel('Time (s)');
ylabel('Amplitude (mV)');
title('Real-Time Clean ECG Signal');
xlim([0, 15]);
ylim([-1, 1]);
grid on;

% Initialize UDP Sender
% try
%     udpSender = udpport("LocalPort", 60000); % Local port for acknowledgment (if needed)
%     unityIp = "127.0.0.1"; % Unity's IP address (localhost)
%     unityPort = 54321;     % Match Unity's receiving port
%     disp("UDP sender initialized successfully.");
% catch ME
%     disp("Error initializing UDP sender:");
%     disp(ME.message);
%     return;
% end

disp("Starting real-time ECG processing and sending data to Unity...");
% Initialize storage
recorded_data = [];
time_data = [];
r_peak_times = [];
rr_intervals_vector = [];
heart_rate_vector = [];
rmssd_vector = [];
hr_time_vector = [];
rmssd_time_vector = [];

% Real-time plotting loop
disp('Starting continuous ECG acquisition...');
temp_buffer = [];
start_time = tic;

while ishandle(figure_handle) % Continue until the figure is closed
    [chunk, timestamps] = inlet.pull_chunk();
    if ~isempty(chunk)
        new_data = chunk(:, :) * scaling_factor;
        %new_data(abs(new_data) > 3 * std(new_data)) = median(new_data); % Outlier removal
        recorded_data = [recorded_data, new_data];
        time_data = [time_data, timestamps];
        temp_buffer = [temp_buffer, new_data];

        if length(temp_buffer) >= 3 
            try
                % R-peak detection
                threshold = 0.5 * std(temp_buffer);
                MPD = round(0.6 * Fs); % Minimum peak distance

                [peaks, locs] = findpeaks(ecg_filtered, 'MinPeakHeight', 0.5, 'MinPeakDistance', 0.4);
                locs = locs(locs > 0 & locs <= length(timestamps));
                if ~isempty(locs)
                    r_peak_times = [r_peak_times, timestamps(locs)];
                end

                % Heart rate and RMSSD calculation
                if length(r_peak_times) > 1
                    rr_intervals = diff(r_peak_times) * 1000; % Convert to ms
                    rr_intervals = rr_intervals(rr_intervals > 400 & rr_intervals < 1500);
                    if ~isempty(rr_intervals)
                        heart_rate = 60000 / mean(rr_intervals);
                        rmssd = sqrt(mean(diff(rr_intervals).^2));
                        rr_intervals_vector = [rr_intervals_vector, rr_intervals];
                        heart_rate_vector = [heart_rate_vector, heart_rate];
                        rmssd_vector = [rmssd_vector, rmssd];
                        hr_time_vector = [hr_time_vector, toc];
                        rmssd_time_vector = [rmssd_time_vector, toc];

                        % % Send RMSSD value to Unity
                        % try
                        %     if ~isnan(rmssd)
                        %         data = sprintf('%f', rmssd); % Convert RMSSD value to string
                        %         write(udpSender, data, "char", unityIp, unityPort); % Send data
                        %         disp(['Sent RMSSD to Unity: ', data]);
                        %     else
                        %         disp('No valid RMSSD to send.');
                        %     end
                        % catch ME
                        %     disp("Error sending data via UDP:");
                        %     disp(ME.message);
                        % end
                    end
                end

                % Update rolling buffer and plot
                num_samples = length(ecg_filtered);
                data_buffer(1:end-num_samples) = data_buffer(num_samples+1:end);
                data_buffer(end-num_samples+1:end) = ecg_filtered;

                set(h, 'YData', data_buffer);
                drawnow;

                temp_buffer = temp_buffer(end-(3*filter_order)+1:end);
            % catch ME
            %     warning('Filtering failed: %s', ME.message);
            end
        end
    else
        pause(1);
    end
end

disp('ECG acquisition stopped...');
% 
% % Save all recorded data after acquisition stops
% disp('Saving all calculated metrics...');
% 
% if ~isempty(rr_intervals_vector)
%     % Save RR Intervals
%     writematrix(rr_intervals_vector', 'RR_Intervals.csv');
%     save('RR_Intervals.mat', 'rr_intervals_vector');
% 
%     % Save Heart Rate over time
%     heart_rate_table = table(hr_time_vector', heart_rate_vector', ...
%                              'VariableNames', {'Time_s', 'Heart_Rate_BPM'});
%     writetable(heart_rate_table, 'Heart_Rate.csv');
%     save('Heart_Rate.mat', 'heart_rate_vector');
% 
%     % Save RMSSD over time
%     rmssd_table = table(rmssd_time_vector', rmssd_vector', ...
%                         'VariableNames', {'Time_s', 'RMSSD_ms'});
%     writetable(rmssd_table, 'RMSSD.csv');
%     save('RMSSD.mat', 'rmssd_vector');
% 
%     % Save Raw ECG Data
%     ecg_table = table(time_data', recorded_data', 'VariableNames', {'Time_s', 'ECG_mV'});
%     writetable(ecg_table, 'ECG_Data.csv');
%     save('ECG_Data.mat', 'recorded_data', 'time_data');
% 
%     disp('All ECG, R-R Intervals, Heart Rate, and RMSSD data saved successfully.');
% else
%     disp('No valid data recorded for R-R Intervals, Heart Rate, or RMSSD.');
% end
% 
% disp('ECG data processing complete.');