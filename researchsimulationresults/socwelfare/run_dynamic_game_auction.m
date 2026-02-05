% Battery Charging Characteristics Data
time = [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60]; % minutes
voltage = [10.52, 10.71, 10.92, 11.10, 11.28, 11.45, 11.62, 11.78, 11.92, 12.04, 12.14, 12.22, 12.28]; % Volts
state_of_charge = [22, 25, 28, 31, 34, 37, 40, 43, 46, 49, 52, 55, 57]; % %

% Create figure
figure('Position', [100, 100, 900, 600]);

% Plot battery voltage over time
plot(time, voltage, '-o', 'LineWidth', 2.5, 'MarkerSize', 8, ...
     'Color', [0.0, 0.4470, 0.7410], 'MarkerFaceColor', [0.0, 0.4470, 0.7410]);

% Set axis labels
xlabel('Time (min)', 'FontSize', 12, 'FontWeight', 'bold');
ylabel('Battery Voltage (V)', 'FontSize', 12, 'FontWeight', 'bold');

% Add title
title('Battery Charging Characteristics', 'FontSize', 14, 'FontWeight', 'bold');

% Set axis limits
xlim([0 60]);
ylim([10 13]);

% Add grid
grid on;
grid minor;
set(gca, 'FontSize', 10);

% Enhance grid appearance
ax = gca;
ax.GridAlpha = 0.3;
ax.MinorGridAlpha = 0.1;

% Add data value labels on each point (optional)
hold on;
for i = 1:length(time)
    text(time(i), voltage(i), sprintf('  %.2fV', voltage(i)), ...
         'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'left', ...
         'FontSize', 8, 'Color', [0.4, 0.4, 0.4]);
end
hold off;

% Display the plot
set(gcf, 'Color', 'w'); % Set background to white