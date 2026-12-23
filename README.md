# Personal Budget Analyser

This is a mobile app I am building with Flutter to see where money goes each month. You add your income and your spending, and it shows you the total income, the total spending, how much money is left, and your savings rate as a percent.

It also shows your spending by category with percentages, your biggest expense, and a warning when a category goes over its budget. You can search your transactions, and add, edit, or delete them. Your data is saved on your phone, so it is still there when you close and open the app again.

The numbers it starts with are sample data in ETB, just so you can see how it works. They are not real finances. You can delete them and add your own.

To run it you need Flutter installed on your computer first. Then go into the project folder and type flutter create . to make the phone folders, then flutter pub get, then flutter run with your phone connected or an emulator open.

The budget maths has its own tests, so I can check the totals, percentages, and savings rate are correct.

A good first check is simple: total spending should be less than total income, so money is left to save.
