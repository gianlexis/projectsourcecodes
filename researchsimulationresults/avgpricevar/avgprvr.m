%% Game-Theoretic Auction Analysis: Average Price and Variance vs Number of Users
% Based on parameters from attached files and US energy market data (2025)
% ESS Capacity: 5.5 MWh shared among households

clear; close all; clc;
rng(42); % Reproducible results

%% Parameters (Based on provided parameter table and load data)
N_range = 10:30;          % Household numbers
T = 24;                   % Time horizon (hours)
C_total = 5500;           % ESS total capacity (kWh)
MC_runs = 20;             % Monte Carlo runs

% ESS Technical Parameters
SOC0 = 2750;              % Initial SOC (50% of capacity)
SOC_min = 550;            % Minimum SOC (10%)
SOC_max = 5500;           % Maximum SOC (100%)
eta_rt = 0.90;            % Round-trip efficiency

% Economic Parameters (US Market 2025)
p_grid = 0.175;           % Grid price ($/kWh)
p_max = 0.60;             % Maximum bid price ($/kWh)
seller_reserve = 0.05;    % Seller reserve price ($/kWh)

% Game-Theoretic Parameters
a_mu = 0.40;              % Base utility coefficient
a_sigma = 0.08;           % Utility coefficient std
b_default = 0.02;         % Quadratic cost parameter
flex_mu = 0.30;           % Flexibility factor mean
flex_width = 0.05;        % Flexibility factor width
strategic_A = 0.60;       % Strategic parameter A
strategic_B = 0.01;       % Strategic parameter B

% Load Profile Data (from loaddata.pdf - 30 households)
avg_loads = [2.32, 4.26, 4.3, 3.13, 4.76, 3.9, 4.06, 4.17, 3.8, 3.79, ...
             4.03, 4.45, 5.71, 5.54, 4.49, 2.83, 3.775, 4.9, 4.8, 3.9, ...
             3.836, 5.6, 4.03, 5.441, 4.23, 4.38, 3.771, 3.806, 4.738, 5.44];

% Base demand profile (24-hour normalized)
base_shape = [0.4, 0.35, 0.3, 0.28, 0.3, 0.6, 0.9, 1.0, 1.1, 1.0, ...
              0.9, 0.85, 0.8, 0.85, 0.9, 1.0, 1.2, 1.4, 1.6, 1.8, ...
              1.6, 1.2, 0.8, 0.5];
base_shape = base_shape / sum(base_shape);

% Initialize results arrays
avg_prices = zeros(length(N_range), 1);
price_variances = zeros(length(N_range), 1);

%% Main Simulation Loop
for idx = 1:length(N_range)
    N = N_range(idx);
    fprintf('Processing N = %d households...\n', N);
    
    mc_prices = zeros(MC_runs, 1);
    
    for mc = 1:MC_runs
        % Generate household parameters
        demand_profiles = zeros(N, T);
        utility_coeffs_a = a_mu + a_sigma * randn(N, 1);
        utility_coeffs_b = b_default * ones(N, 1);
        flexibility_factors = flex_mu + flex_width * randn(N, 1);
        
        % Generate demand profiles based on load data
        for n = 1:N
            household_idx = mod(n-1, 30) + 1; % Cyclic indexing
            daily_energy = avg_loads(household_idx) * 24 * 0.65; % Load factor
            
            for t = 1:T
                demand_profiles(n, t) = daily_energy * base_shape(t) * ...
                                      (1 + 0.05 * randn()); % 5% noise
            end
            
            demand_profiles(n, :) = demand_profiles(n, :) * flexibility_factors(n);
        end
        
        % Game-Theoretic Auction Process
        bids = zeros(N, T);
        max_iterations = 50;
        nash_tolerance = 0.001;
        
        for iter = 1:max_iterations
            old_bids = bids;
            
            % Update each household's bidding strategy
            for n = 1:N
                for t = 1:T
                    demand = demand_profiles(n, t);
                    other_bids_sum = sum(bids(:, t)) - bids(n, t);
                    capacity_ratio = min(1, C_total / (24 * sum(demand_profiles(:))));
                    
                    % Game-theoretic optimal bidding
                    marginal_val = utility_coeffs_a(n) - 2 * utility_coeffs_b(n) * demand;
                    strategic_factor = strategic_A - strategic_B * other_bids_sum;
                    
                    new_bid = max(seller_reserve, min(p_max, ...
                              marginal_val * strategic_factor * capacity_ratio));
                    
                    bids(n, t) = new_bid;
                end
            end
            
            % Check Nash equilibrium convergence
            if norm(bids - old_bids, 'fro') < nash_tolerance
                break;
            end
        end
        
        % Allocate storage based on merit order
        clearing_prices = zeros(T, 1);
        
        for t = 1:T
            [sorted_bids, bid_order] = sort(bids(:, t), 'descend');
            available_capacity = C_total / T;
            
            allocated_this_hour = 0;
            clearing_price = seller_reserve;
            
            for i = 1:N
                household = bid_order(i);
                requested = demand_profiles(household, t);
                
                if allocated_this_hour + requested <= available_capacity
                    allocated_this_hour = allocated_this_hour + requested;
                    clearing_price = sorted_bids(i);
                else
                    remaining = available_capacity - allocated_this_hour;
                    if remaining > 0
                        clearing_price = sorted_bids(i);
                    end
                    break;
                end
            end
            
            clearing_prices(t) = clearing_price;
        end
        
        mc_prices(mc) = mean(clearing_prices);
    end
    
    % Store results
    avg_prices(idx) = mean(mc_prices);
    price_variances(idx) = var(mc_prices);
end

%% Display Results
fprintf('\n=== GAME-THEORETIC AUCTION RESULTS ===\n');
fprintf('Households | Avg Price ($/kWh) | Variance\n');
fprintf('-----------|-------------------|----------\n');
for idx = 1:length(N_range)
    fprintf('%10d | %17.4f | %.6f\n', N_range(idx), avg_prices(idx), price_variances(idx));
end

%% Create Visualization with Clear Y-Axis Calibration
figure('Position', [100, 100, 900, 700]);

% Left y-axis (Average Price) - FIXED CALIBRATION
yyaxis left
plot(N_range, avg_prices, 'b-o', 'LineWidth', 2.5, 'MarkerSize', 8, 'MarkerFaceColor', 'b');
ylabel('Average Price ($/kWh)', 'FontSize', 14, 'Color', 'b', 'FontWeight', 'bold');

% Set clear y-axis limits and ticks
y_min = floor(min(avg_prices) * 100) / 100;  % Round down to nearest 0.01
y_max = ceil(max(avg_prices) * 100) / 100;   % Round up to nearest 0.01
ylim([y_min - 0.005, y_max + 0.005]);

% Use 0.01 increments for clear readability (instead of 0.0002)
yticks(y_min:0.01:y_max);

% Format to 4 decimal places as requested
ax = gca;
ax.YColor = 'b';
ax.YAxis(1).TickLabelFormat = '%.4f';
ax.YAxis(1).FontSize = 12;
ax.YAxis(1).FontWeight = 'bold';

% Right y-axis (Variance)
yyaxis right
plot(N_range, price_variances, 'r-s', 'LineWidth', 2.5, 'MarkerSize', 8, 'MarkerFaceColor', 'r');
ylabel('Variance', 'FontSize', 14, 'Color', 'r', 'FontWeight', 'bold');
ylim([0, max(price_variances) * 1.15]);
ax.YColor = 'r';
ax.YAxis(2).FontSize = 12;
ax.YAxis(2).FontWeight = 'bold';

% X-axis settings
xlabel('Number of Households', 'FontSize', 14, 'FontWeight', 'bold');
xlim([9.5, 30.5]);
xticks(10:2:30);
ax.XAxis.FontSize = 12;
ax.XAxis.FontWeight = 'bold';

% Chart formatting
title('Game-Theoretic Auction: Average Price and Variance vs Number of Users', ...
      'FontSize', 16, 'FontWeight', 'bold');
grid on;
ax.GridAlpha = 0.3;
ax.GridLineStyle = '--';

% Enhanced legend
legend({'Average Price ($/kWh)', 'Variance'}, 'Location', 'northeast', ...
       'FontSize', 12, 'FontWeight', 'bold', 'Box', 'on');

% Add text box with key statistics
dim = [0.15 0.75 0.3 0.15];
str = sprintf('Price Range: %.4f - %.4f $/kWh\nMax Variance: %.6f\nMin Variance: %.6f', ...
              min(avg_prices), max(avg_prices), max(price_variances), min(price_variances));
annotation('textbox', dim, 'String', str, 'FitBoxToText', 'on', ...
          'BackgroundColor', 'white', 'EdgeColor', 'black', 'FontSize', 10);

%% Save results
results_table = table(N_range', avg_prices, price_variances, ...
                     'VariableNames', {'Households', 'AvgPrice', 'Variance'});
writetable(results_table, 'game_theoretic_auction_results.csv');

fprintf('\nResults saved to: game_theoretic_auction_results.csv\n');
fprintf('Visualization created with clear y-axis calibration (0.01 increments)\n');
fprintf('Left y-axis shows prices with 4 decimal precision: %.4f to %.4f $/kWh\n', ...
        min(avg_prices), max(avg_prices));
